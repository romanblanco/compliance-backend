# frozen_string_literal: true

require 'yaml'

# rubocop:disable Metrics/BlockLength
SupportedSsg = Struct.new(:id, :package, :version, :profiles,
                          :os_major_version, :os_minor_version, :os_name,
                          keyword_init: true) do
  include SupportedSsgIdentity

  OS_NAME = 'RHEL'
  self::OS_NAME = OS_NAME

  CACHE_PREFIX = 'SupportedSsg/datastreams'

  def initialize(os_name: OS_NAME, **attributes)
    super
  end

  def comparable_version
    Gem::Version.new(version)
  end

  def version_with_revision
    Gem::Version.new(
      package.sub(/^scap-security-guide-/, '').sub(/\.(?:el|fc).*$/, '')
    )
  end

  class << self
    def supported?(ssg_version:, os_major_version:, os_minor_version:, os_name: OS_NAME)
      ssg_versions_for_os(os_major_version, os_minor_version, os_name: os_name)
        .include?(ssg_version)
    end

    def for_os(os_major_version, os_minor_version, os_name: OS_NAME)
      for_major = by_os_major(os_name: os_name)[os_major_version.to_s] || []

      if minor_agnostic?(os_major_version, os_name: os_name)
        return for_major.select { |ssg| ssg.os_minor_version == '0' }
      end

      for_major.select { |ssg| ssg.os_minor_version == os_minor_version.to_s }
    end

    def resolve_minor(os_major_version, os_minor_version, os_name: OS_NAME)
      return 0 if minor_agnostic?(os_major_version, os_name: os_name)

      os_minor_version.to_s.to_i
    end

    # A major is minor-agnostic when it ships only a minor-0 datastream (upstream/IoP), which then
    # acts as a wildcard covering every minor. Hosted majors ship a datastream per minor.
    def minor_agnostic?(os_major_version, os_name: OS_NAME)
      return false unless os_name == OS_NAME

      minors = by_os_major(os_name: os_name)[os_major_version.to_s]&.map(&:os_minor_version)&.uniq
      minors == ['0']
    end

    def ssg_versions_for_os(os_major_version, os_minor_version, os_name: OS_NAME)
      for_os(os_major_version, os_minor_version, os_name: os_name).map(&:version).uniq
    end

    def versions
      all.map(&:version).uniq
    end

    def all(force = false)
      raw_supported(force)['supported'].flat_map do |platform, packages|
        supported_for_platform(platform, packages)
      end
    end

    def revision(force = false)
      @revision = nil if force

      @revision ||= raw_supported(force)['revision']
    end

    # Multilevel map of latest supported SSG for OS major and minor version
    def latest_map
      cache_wrapper(:map) { build_latest_map }
    end

    def by_os_major(os_name: OS_NAME)
      all.select { |ssg| ssg.os_name == os_name }.group_by(&:os_major_version)
    end

    def by_ssg_version(force = false)
      cache_wrapper(:'by-ssg', force) { all(true).group_by(&:version) }
    end

    def clear
      Rails.cache.delete_matched("#{CACHE_PREFIX}/*")
    end

    private

    def supported_for_platform(platform, packages)
      major, minor = os_version(platform)
      packages.map do |raw_attrs|
        new(
          os_major_version: major,
          os_minor_version: minor,
          os_name: platform_name(platform),
          **map_attributes(platform, raw_attrs)
        )
      end
    end

    def map_attributes(platform, raw_attrs)
      attrs = raw_attrs.slice('package', 'version', 'profiles')
      attrs[:id] = "#{platform}:#{raw_attrs['package']}"
      attrs.symbolize_keys
    end

    def os_version(platform)
      platform.scan(/(\d+)\.(\d+)$/)[0]
    end

    def platform_name(platform)
      return OS_NAME if platform.start_with?('RHEL-')
      return 'Fedora' if platform.start_with?('FEDORA-')

      raise ArgumentError, "Unsupported SSG platform: #{platform}"
    end

    def raw_supported(force = false)
      cache_wrapper(:raw, force) do
        SsgConfigDownloader.update_ssg_ds
        YAML.safe_load(SsgConfigDownloader.ssg_ds)
      end
    end

    def build_latest_map
      all.select { |ssg| ssg.os_name == OS_NAME }.group_by(&:os_major_version).transform_values do |major_ssgs|
        major_ssgs
          .group_by(&:os_minor_version)
          .transform_values do |minor_ssgs|
            minor_ssgs.max_by(&:comparable_version)
          end.freeze
      end.freeze
    end

    # The optional force parameter is responsible for bypassing the cache when importing
    def cache_wrapper(key, force = false, &block)
      force ? block.call : Rails.cache.fetch("#{CACHE_PREFIX}/#{key}", expires_on: 1.day, &block)
    end
  end
end
# rubocop:enable Metrics/BlockLength
