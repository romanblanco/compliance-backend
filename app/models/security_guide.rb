# frozen_string_literal: true

# Model for Security Guides
class SecurityGuide < ApplicationRecord
  include RuleTree

  has_many :profiles, class_name: 'Profile', dependent: :destroy
  has_many :value_definitions, class_name: 'ValueDefinition', dependent: :destroy
  has_many :rules, class_name: 'Rule', dependent: :destroy
  has_many :rule_groups, class_name: 'RuleGroup', dependent: :destroy

  searchable_by :title, %i[like unlike eq ne]
  searchable_by :version, %i[eq ne]
  searchable_by :ref_id, %i[eq ne in notin]
  searchable_by :os_major_version, %i[eq ne]

  searchable_by :profile_ref_id, %i[eq] do |_key, _op, val|
    ids = ::Profile.unscoped.where(ref_id: val).select(:security_guide_id)

    { conditions: "security_guides.id IN (#{ids.to_sql})" }
  end

  searchable_by :supported_profile, %i[eq] do |_key, _op, val|
    ref_id, os_minor = val.split(':')

    ids = ::Profile.unscoped.joins(:os_minor_versions).where(
      ref_id: ref_id, os_minor_versions: { os_minor_version: os_minor.to_i }
    ).select(:security_guide_id)

    { conditions: "security_guides.id IN (#{ids.to_sql})" }
  end

  sortable_by :title
  sortable_by :version, version_to_array(arel_table[:version])
  sortable_by :os_major_version

  def self.os_versions
    reselect(:os_major_version).distinct.reorder(:os_major_version).map(&:os_major_version)
  end

  def self.os_name_for_ref_id(ref_id)
    case ref_id
    when /\Axccdf_org\.ssgproject\.content_benchmark_RHEL-\d+\z/ then 'RHEL'
    when 'xccdf_org.ssgproject.content_benchmark_FEDORA' then 'Fedora'
    end
  end

  def os_name
    self.class.os_name_for_ref_id(ref_id)
  end

  def self.from_parser(obj, os_major_version: nil)
    record = find_or_initialize_by(ref_id: obj.id, version: obj.version)
    record.assign_attributes(
      title: obj.title,
      description: obj.description,
      os_major_version: parser_os_major(obj, record, os_major_version)
    )
    record
  end

  def self.parser_os_major(obj, record, os_major_version)
    return obj.id[/(?<=RHEL-)\d+/] unless os_name_for_ref_id(obj.id) == 'Fedora'

    if record.persisted? && os_major_version && record.os_major_version != os_major_version.to_i
      raise ArgumentError, 'Fedora benchmark version is already associated with another OS release'
    end

    os_major_version || record.os_major_version
  end
  private_class_method :parser_os_major
end
