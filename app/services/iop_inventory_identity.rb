# frozen_string_literal: true

require 'base64'
require 'json'

# Checks consistency of a system identity delivered by a trusted Inventory pipeline.
# The identity header is not signed; gateway, ingress, and Kafka must establish trust.
class IopInventoryIdentity
  UUID_PATTERN = /\A[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\z/i
  EMPTY_UUID = '00000000-0000-0000-0000-000000000000'

  def self.consistent?(event)
    new(event).consistent?
  end

  def initialize(event)
    @event = event
  end

  def consistent?
    host, metadata = event_parts
    return false unless host

    document = decode_identity(metadata)
    return false unless document

    identity = document['identity']
    return false unless satellite_system?(identity)
    return false unless document.dig('entitlements', 'insights', 'is_entitled') == true

    matching_organizations?(host, metadata, identity) && matching_host_ids?(host, identity)
  rescue ArgumentError, JSON::ParserError, TypeError
    false
  end

  private

  def event_parts
    return unless @event.is_a?(Hash)

    host, metadata = @event.values_at('host', 'platform_metadata')
    return unless host.is_a?(Hash) && metadata.is_a?(Hash) && host['system_profile'].is_a?(Hash)

    [host, metadata]
  end

  def decode_identity(metadata)
    encoded = metadata['b64_identity']
    return unless encoded.is_a?(String)

    document = JSON.parse(Base64.strict_decode64(encoded))
    document if document.is_a?(Hash)
  end

  def satellite_system?(identity)
    identity.is_a?(Hash) && identity['system'].is_a?(Hash) &&
      identity['type'] == 'System' && identity['auth_type'] == 'cert-auth' &&
      identity['system']['cert_type'] == 'satellite'
  end

  def matching_organizations?(host, metadata, identity)
    org_id = host['org_id']
    org_id.is_a?(String) && !org_id.strip.empty? &&
      org_id == metadata['org_id'] && org_id == identity['org_id']
  end

  def matching_host_ids?(host, identity)
    ids = [
      host['id'], host['subscription_manager_id'], host['system_profile']['owner_id'], identity['system']['cn']
    ]
    return false unless ids.all? { |id| id.is_a?(String) && UUID_PATTERN.match?(id) }

    normalized = ids.map(&:downcase)
    normalized.first != EMPTY_UUID && normalized.uniq.one?
  end
end
