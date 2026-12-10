# frozen_string_literal: true

require 'rails_helper'

RSpec.describe IopInventoryIdentity do
  let(:host_id) { Faker::Internet.uuid }
  let(:org_id) { Faker::Internet.uuid }
  let(:identity) do
    {
      'identity' => {
        'type' => 'System', 'auth_type' => 'cert-auth', 'org_id' => org_id,
        'system' => { 'cert_type' => 'satellite', 'cn' => host_id }
      },
      'entitlements' => { 'insights' => { 'is_entitled' => true } }
    }
  end
  let(:event) do
    {
      'host' => {
        'id' => host_id, 'org_id' => org_id, 'subscription_manager_id' => host_id,
        'system_profile' => { 'owner_id' => host_id }
      },
      'platform_metadata' => { 'org_id' => org_id, 'b64_identity' => Base64.strict_encode64(identity.to_json) }
    }
  end

  def update_identity
    event['platform_metadata']['b64_identity'] = Base64.strict_encode64(identity.to_json)
  end

  it 'accepts a consistent certificate, organization, host and owner' do
    expect(described_class.consistent?(event)).to be(true)
  end

  it 'accepts different UUID capitalization' do
    event['host']['subscription_manager_id'] = host_id.upcase
    expect(described_class.consistent?(event)).to be(true)
  end

  %w[id subscription_manager_id].each do |field|
    it "rejects a mismatched host #{field}" do
      event['host'][field] = Faker::Internet.uuid
      expect(described_class.consistent?(event)).to be(false)
    end
  end

  it 'rejects mismatched owners and certificate subjects' do
    event['host']['system_profile']['owner_id'] = Faker::Internet.uuid
    expect(described_class.consistent?(event)).to be(false)
    event['host']['system_profile']['owner_id'] = host_id
    identity['identity']['system']['cn'] = Faker::Internet.uuid
    update_identity
    expect(described_class.consistent?(event)).to be(false)
  end

  it 'rejects an all-zero UUID' do
    zero = described_class::EMPTY_UUID
    event['host']['id'] = zero
    event['host']['subscription_manager_id'] = zero
    event['host']['system_profile']['owner_id'] = zero
    identity['identity']['system']['cn'] = zero
    update_identity
    expect(described_class.consistent?(event)).to be(false)
  end

  it 'rejects mismatched organizations' do
    event['platform_metadata']['org_id'] = Faker::Internet.uuid
    expect(described_class.consistent?(event)).to be(false)
  end

  it 'rejects user and non-certificate identities' do
    identity['identity']['type'] = 'User'
    update_identity
    expect(described_class.consistent?(event)).to be(false)
    identity['identity']['type'] = 'System'
    identity['identity']['auth_type'] = 'jwt-auth'
    update_identity
    expect(described_class.consistent?(event)).to be(false)
  end

  it 'requires satellite certificate authentication and entitlement' do
    identity['identity']['system']['cert_type'] = 'system'
    update_identity
    expect(described_class.consistent?(event)).to be(false)
    identity['identity']['system']['cert_type'] = 'satellite'
    identity['entitlements']['insights']['is_entitled'] = false
    update_identity
    expect(described_class.consistent?(event)).to be(false)
  end

  it 'rejects malformed event and identity data' do
    expect(described_class.consistent?(nil)).to be(false)
    event['platform_metadata']['b64_identity'] = '@@@'
    expect(described_class.consistent?(event)).to be(false)
  end
end
