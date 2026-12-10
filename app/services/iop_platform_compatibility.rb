# frozen_string_literal: true

# Checks live Inventory identity without inferring distribution from version numbers.
class IopPlatformCompatibility
  def self.scope_assignable(candidates, policy:, b64_identity:)
    unless SupportedSsg.minor_agnostic?(policy.os_major_version, os_name: policy.os_name)
      candidates = candidates.os_minor_versions(policy.os_minor_versions)
    end
    return candidates unless ActiveModel::Type::Boolean.new.cast(Settings.iop_mode)

    ids = matching_ids(candidates.to_a, policy: policy, b64_identity: b64_identity)
    candidates.where(id: ids)
  end

  def self.matching_ids(systems, policy:, b64_identity:)
    return [] if b64_identity.blank? || policy.os_name.blank?

    inventory = Insights::Api::Common::HostInventory.new(b64_identity: b64_identity)
    os_by_id = inventory.operating_systems(systems.map(&:id))
    systems.filter_map do |system|
      system.id if compatible?(os_by_id[system.id], system, policy)
    end
  end

  def self.compatible?(os, system, policy)
    return false unless os.is_a?(Hash)

    os['name'] == policy.os_name &&
      os['major'].is_a?(Integer) && os['major'] == policy.os_major_version &&
      os['major'] == system.os_major_version &&
      os['minor'].is_a?(Integer) && os['minor'] == system.os_minor_version
  end
  private_class_method :compatible?
end
