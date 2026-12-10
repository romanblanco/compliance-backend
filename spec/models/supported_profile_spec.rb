# frozen_string_literal: true

require 'rails_helper'

RSpec.describe SupportedProfile do
  it 'filters profiles by their actual security guide' do
    fedora = FactoryBot.create(:security_guide, ref_id: 'xccdf_org.ssgproject.content_benchmark_FEDORA',
                                                os_major_version: 45)
    fedora_profile = FactoryBot.create(:profile, security_guide: fedora, supports_minors: [0])
    rhel_profile = FactoryBot.create(:profile, supports_minors: [0])

    result = described_class.search_for("security_guide_id = #{fedora.id}")

    expect(result.pluck(:ref_id)).to include(fedora_profile.ref_id)
    expect(result.pluck(:ref_id)).not_to include(rhel_profile.ref_id)
  end

  it 'returns the security guide benchmark identifier' do
    profile = FactoryBot.create(:profile, supports_minors: [0])
    supported = described_class.find_by!(ref_id: profile.ref_id)

    expect(supported.security_guide_ref_id).to eq(profile.security_guide.ref_id)
  end

  it 'supports filtering by multiple security guide IDs' do
    profiles = Array.new(2) { FactoryBot.create(:profile, supports_minors: [0]) }
    ids = profiles.map(&:security_guide_id)

    result = described_class.search_for("security_guide_id ^ (#{ids.join(',')})")

    expect(result.pluck(:ref_id)).to contain_exactly(*profiles.map(&:ref_id))
  end
end
