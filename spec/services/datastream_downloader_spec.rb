# frozen_string_literal: true

require 'rails_helper'

RSpec.describe DatastreamDownloader do
  describe '#datastream_url' do
    let(:base_url) { Settings.private_endpoints.compliance_ssg.url }

    it 'uses the existing RHEL content path' do
      ssg = SupportedSsg.new(os_major_version: '9', package: 'scap-security-guide-0.1.81')

      expect(described_class.new([]).datastream_url(ssg))
        .to eq("#{base_url}/datastreams/rhel9/scap-security-guide-0.1.81/ssg-rhel9-ds.xml")
    end

    it 'uses the Fedora content path' do
      ssg = SupportedSsg.new(os_name: 'Fedora', os_major_version: '45', package: 'scap-security-guide-0.1.82')

      expect(described_class.new([]).datastream_url(ssg))
        .to eq("#{base_url}/datastreams/fedora/scap-security-guide-0.1.82/ssg-fedora-ds.xml")
    end

    it 'rejects unknown OS names instead of treating them as RHEL' do
      ssg = SupportedSsg.new(os_name: Faker::Lorem.word, os_major_version: '9', package: Faker::Lorem.word)

      expect { described_class.new([]).datastream_url(ssg) }.to raise_error(ArgumentError)
    end
  end

  describe '#default_supported_ssgs' do
    it 'keeps different distributions with the same version and major' do
      packages = %w[RHEL Fedora].map do |os_name|
        SupportedSsg.new(
          os_name: os_name, os_major_version: '9', version: '0.1.82', package: 'scap-security-guide-0.1.82'
        )
      end
      allow(SupportedSsg).to receive(:all).with(true).and_return(packages)

      expect(described_class.new.default_supported_ssgs.map(&:os_name)).to contain_exactly('RHEL', 'Fedora')
    end
  end
end
