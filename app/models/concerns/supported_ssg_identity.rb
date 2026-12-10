# frozen_string_literal: true

# Distribution-specific benchmark and datastream identity.
module SupportedSsgIdentity
  extend ActiveSupport::Concern

  def product
    self.class.product_for(os_name: os_name, os_major_version: os_major_version)
  end

  def ref_id
    benchmark = case os_name
                when self.class::OS_NAME then "#{os_name}-#{os_major_version}"
                when 'Fedora' then 'FEDORA'
                else raise ArgumentError, "Unsupported OS name: #{os_name}"
                end
    "xccdf_org.ssgproject.content_benchmark_#{benchmark}"
  end

  class_methods do
    def product_for(os_name:, os_major_version:)
      case os_name
      when self::OS_NAME then "rhel#{os_major_version}"
      when 'Fedora' then 'fedora'
      else raise ArgumentError, "Unsupported OS name: #{os_name}"
      end
    end
  end
end
