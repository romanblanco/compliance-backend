# frozen_string_literal: true

require 'rails_helper'

describe Report do
  describe '#os_name' do
    it 'reads the benchmark from the association or the autojoined field' do
      guide = FactoryBot.create(:security_guide, ref_id: 'xccdf_org.ssgproject.content_benchmark_FEDORA',
                                                 os_major_version: 45)
      policy = FactoryBot.create(:policy, profile: FactoryBot.create(:profile, security_guide: guide))
      report = described_class.find(policy.id)
      expect(report.os_name).to eq('Fedora')

      joined = described_class.where.associated(:security_guide).select(
        described_class.arel_table[Arel.star],
        SecurityGuide.arel_table.alias('security_guide')[:ref_id].as('security_guide__ref_id')
      ).find(policy.id)
      allow(joined).to receive(:security_guide).and_return(nil)
      expect(joined.os_name).to eq('Fedora')
    end
  end

  describe '.os_versions' do
    let(:versions) { [7, 8, 9] }

    before do
      versions.each do |version|
        FactoryBot.create_list(:policy, (1..10).to_a.sample, os_major_version: version)
      end
    end

    subject { described_class.where.associated(:security_guide) }

    it 'returns a unique and sorted set of all versions' do
      expect(subject.os_versions).to eq(versions)
    end
  end
end
