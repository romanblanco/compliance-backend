# frozen_string_literal: true

require 'rails_helper'

RSpec.describe XccdfTailoringFile do
  let(:profile) do
    instance_double(Profile, ref_id: Faker::Lorem.word, title: Faker::Lorem.sentence,
                             description: Faker::Lorem.paragraph, rules: [])
  end
  let(:policy) { instance_double(Policy, ref_id: Faker::Lorem.word) }
  let(:tailoring) do
    instance_double(Tailoring, id: SecureRandom.uuid, security_guide: guide, profile: profile, policy: policy)
  end

  [
    ['RHEL', 9, 'ssg-rhel9-ds.xml'],
    ['Fedora', 45, 'ssg-fedora-ds.xml']
  ].each do |os_name, major, filename|
    context "with #{os_name} content" do
      let(:guide) do
        instance_double(SecurityGuide, id: SecureRandom.uuid, os_name: os_name, os_major_version: major,
                                       ref_id: Faker::Lorem.word,
                                       version: '0.1.82', rules: [])
      end

      it 'references the correct datastream in tailoring output' do
        document = Nokogiri::XML(described_class.new(profile: tailoring).output)
        expect(document.at_xpath('//*[local-name()="benchmark"]')['href']).to eq(filename)
      end
    end
  end
end
