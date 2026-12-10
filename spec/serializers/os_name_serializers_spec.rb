# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Operating system serializers' do
  let(:guide) do
    FactoryBot.create(:security_guide, ref_id: 'xccdf_org.ssgproject.content_benchmark_FEDORA', os_major_version: 45)
  end
  let(:policy) { FactoryBot.create(:policy, profile: FactoryBot.create(:profile, security_guide: guide)) }

  it 'serializes the operating system for a security guide' do
    serializer = SecurityGuideSerializer.new(context: { joined: [] })
    expect(serializer.serialize(guide)['os_name']).to eq('Fedora')
  end

  it 'serializes the operating system for a policy' do
    serializer = PolicySerializer.new(context: { joined: { security_guide: true } })
    expect(serializer.serialize(policy)['os_name']).to eq('Fedora')
  end

  it 'serializes the operating system for a report' do
    serializer = ReportSerializer.new(context: { joined: %i[security_guide reporting_and_non_reporting_systems] })
    expect(serializer.serialize(Report.find(policy.id))['os_name']).to eq('Fedora')
  end

  it 'serializes the benchmark identity for a supported profile' do
    profile = FactoryBot.create(:profile, security_guide: guide, supports_minors: [0])
    supported = SupportedProfile.find_by!(ref_id: profile.ref_id)
    serializer = SupportedProfileSerializer.new(context: { joined: [:security_guide] })

    expect(serializer.serialize(supported)['security_guide_ref_id']).to eq(guide.ref_id)
  end
end
