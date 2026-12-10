# frozen_string_literal: true

require 'rails_helper'

RSpec.describe IopPlatformCompatibility do
  let(:identity) { Faker::Lorem.word }
  let(:host_id) { Faker::Internet.uuid }
  let(:policy) { instance_double(Policy, os_name: 'Fedora', os_major_version: 45, os_minor_versions: [0]) }
  let(:system) { instance_double(System, id: host_id, os_major_version: 45, os_minor_version: 0) }
  let(:inventory) { instance_double(Insights::Api::Common::HostInventory) }

  before do
    allow(Insights::Api::Common::HostInventory).to receive(:new).with(b64_identity: identity).and_return(inventory)
  end

  it 'accepts matching Fedora identity and version using the original request identity' do
    allow(inventory).to receive(:operating_systems).with([host_id])
                                                   .and_return(
                                                     host_id => { 'name' => 'Fedora', 'major' => 45, 'minor' => 0 }
                                                   )

    expect(described_class.matching_ids([system], policy: policy, b64_identity: identity)).to eq([host_id])
  end

  it 'rejects different or missing distribution and version details' do
    [
      { 'name' => 'RHEL', 'major' => 45, 'minor' => 0 },
      { 'name' => 'Fedora', 'major' => 42, 'minor' => 0 },
      { 'name' => 'Fedora', 'major' => 45, 'minor' => nil },
      nil
    ].each do |os|
      allow(inventory).to receive(:operating_systems).and_return(host_id => os)
      expect(described_class.matching_ids([system], policy: policy, b64_identity: identity)).to be_empty
    end
  end

  it 'does not fetch Inventory without the original identity' do
    expect(Insights::Api::Common::HostInventory).not_to receive(:new)
    expect(described_class.matching_ids([system], policy: policy, b64_identity: nil)).to be_empty
  end

  it 'propagates Inventory errors without treating hosts as compatible' do
    allow(inventory).to receive(:operating_systems).and_raise(Faraday::ServerError, Faker::Lorem.sentence)
    expect { described_class.matching_ids([system], policy: policy, b64_identity: identity) }
      .to raise_error(Faraday::ServerError)
  end

  it 'does not call Inventory for hosted assignments' do
    scope = double(:scope)
    allow(Settings).to receive(:iop_mode).and_return(false)
    allow(SupportedSsg).to receive(:minor_agnostic?).and_return(false)
    allow(scope).to receive(:os_minor_versions).with([0]).and_return(scope)
    expect(Insights::Api::Common::HostInventory).not_to receive(:new)

    expect(described_class.scope_assignable(scope, policy: policy, b64_identity: identity)).to eq(scope)
  end
end
