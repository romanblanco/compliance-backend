# frozen_string_literal: true

module Xccdf
  # Methods related to saving the profile OS minor version support matrix
  module ProfileOsMinorVersions
    extend ActiveSupport::Concern

    included do
      def save_profile_os_minor_versions
        ::ProfileOsMinorVersion.transaction do
          # Delete all existing mappings for the given benchmark
          old_profile_os_minor_versions.delete_all
          # Import the new mappings
          ::ProfileOsMinorVersion.import!(new_profile_os_minor_versions)
        end
      end

      private

      def new_profile_os_minor_versions
        @profiles.flat_map do |profile|
          os_minor_versions(profile).map do |os_minor_version|
            ::ProfileOsMinorVersion.new(profile: profile, os_minor_version: os_minor_version)
          end
        end
      end

      def old_profile_os_minor_versions
        @old_profile_os_minor_versions ||= ::ProfileOsMinorVersion.where(profile: profiles.map(&:id))
      end

      def os_minor_versions(profile)
        Array(SupportedSsg.by_ssg_version(true)[security_guide.version])
          .select do |ssg|
            ssg.os_name == security_guide.os_name &&
              ssg.os_major_version == security_guide.os_major_version.to_s &&
              profile_supported?(ssg, profile)
          end
          .map(&:os_minor_version)
      end

      def profile_supported?(ssg, profile)
        return true unless ssg.os_name == 'Fedora'
        return false unless ssg.profiles.is_a?(Hash)

        short_ref_id = profile.ref_id.delete_prefix('xccdf_org.ssgproject.content_profile_')
        ssg.profiles.key?(short_ref_id)
      end
    end
  end
end
