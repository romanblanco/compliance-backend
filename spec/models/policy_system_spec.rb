# frozen_string_literal: true

require 'rails_helper'

RSpec.describe PolicySystem do
  let(:system) { FactoryBot.build(:system, os_major_version: 45, os_minor_version: 0) }
  let(:policy) { FactoryBot.build(:policy, os_major_version: 45) }
  let(:identity) { Faker::Lorem.word }
  let(:assignment) { described_class.new(system: system, policy: policy, inventory_identity: identity) }

  before do
    allow(policy).to receive(:os_major_version).and_return(system.os_major_version)
    allow(policy).to receive(:supports_minor?).and_return(true)
  end

  it 'keeps hosted version matching independent of the IoP Inventory lookup' do
    allow(Settings).to receive(:iop_mode).and_return(false)
    expect(IopPlatformCompatibility).not_to receive(:matching_ids)
    assignment.system_supported?
    expect(assignment.errors).to be_empty
  end

  it 'accepts an IoP host only when Inventory confirms the policy distribution' do
    allow(Settings).to receive(:iop_mode).and_return(true)
    expect(IopPlatformCompatibility).to receive(:matching_ids)
      .with([system], policy: policy, b64_identity: identity).and_return([system.id])
    assignment.system_supported?
    expect(assignment.errors).to be_empty
  end

  it 'rejects an IoP host when Inventory does not confirm its distribution' do
    allow(Settings).to receive(:iop_mode).and_return(true)
    allow(IopPlatformCompatibility).to receive(:matching_ids).and_return([])
    assignment.system_supported?
    expect(assignment.errors[:system]).to include('Unsupported operating system')
  end
end
