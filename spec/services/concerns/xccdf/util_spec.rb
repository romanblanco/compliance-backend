# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Xccdf::Util do
  subject(:service) { Class.new { include Xccdf::Util }.new }

  describe '#save_all_security_guide_info' do
    before do
      allow(service).to receive(:save_security_guide)
      allow(service).to receive(:save_value_definitions)
      allow(service).to receive(:save_profiles)
      allow(service).to receive(:save_rule_groups)
      allow(service).to receive(:save_rules)
      allow(service).to receive(:save_fixes)
      allow(service).to receive(:save_rule_group_relationships)
      allow(service).to receive(:save_profile_rules)
      allow(service).to receive(:save_profile_os_minor_versions)
    end

    context 'when the existing data differs from the op data' do
      before do
        allow(service).to receive(:security_guide_contents_equal_to_op?).and_return(false)
      end

      it 'runs the pipeline' do
        service.save_all_security_guide_info

        expect(service).to have_received(:save_security_guide)
        expect(service).to have_received(:save_value_definitions)
        expect(service).to have_received(:save_profiles)
        expect(service).to have_received(:save_rule_groups)
        expect(service).to have_received(:save_rules)
        expect(service).to have_received(:save_fixes)
        expect(service).to have_received(:save_rule_group_relationships)
        expect(service).to have_received(:save_profile_rules)
        expect(service).to have_received(:save_profile_os_minor_versions)
      end
    end

    context 'when existing RHEL data matches the op data' do
      before do
        allow(service).to receive(:security_guide_contents_equal_to_op?).and_return(true)
        allow(service).to receive(:security_guide).and_return(instance_double(SecurityGuide, os_name: 'RHEL'))
      end

      it 'short-circuits' do
        service.save_all_security_guide_info

        expect(service).not_to have_received(:save_security_guide)
        expect(service).not_to have_received(:save_value_definitions)
        expect(service).not_to have_received(:save_profiles)
        expect(service).not_to have_received(:save_rule_groups)
        expect(service).not_to have_received(:save_rules)
        expect(service).not_to have_received(:save_fixes)
        expect(service).not_to have_received(:save_rule_group_relationships)
        expect(service).not_to have_received(:save_profile_rules)
        expect(service).not_to have_received(:save_profile_os_minor_versions)
      end
    end
  end

  describe 'refreshing supported profiles for an unchanged guide' do
    let(:benchmark) do
      OpenStruct.new(profiles: [], groups: [], rules: [], values: [], rule_references: [])
    end
    let(:importer) { DatastreamImporter.new(Faker::File.file_name) }
    let(:guide) do
      FactoryBot.create(:security_guide, ref_id: 'xccdf_org.ssgproject.content_benchmark_FEDORA',
                                         os_major_version: 45)
    end
    let!(:profile) do
      FactoryBot.create(:profile, security_guide: guide,
                                  ref_id: 'xccdf_org.ssgproject.content_profile_standard',
                                  supports_minors: [0])
    end
    let(:catalog_profiles) { {} }
    let(:ssg) do
      SupportedSsg.new(os_name: 'Fedora', os_major_version: '45', os_minor_version: '0',
                       version: guide.version, profiles: catalog_profiles)
    end

    before do
      allow_any_instance_of(DatastreamImporter).to receive(:op_datastream_file)
        .and_return(OpenStruct.new(benchmark: benchmark))
      allow(importer).to receive(:security_guide).and_return(guide)
      allow(importer).to receive(:security_guide_contents_equal_to_op?).and_return(true)
      allow(SupportedSsg).to receive(:by_ssg_version).with(true).and_return(guide.version => [ssg])
    end

    it 'removes applicability when a profile is removed from the catalog' do
      importer.import!

      expect(profile.os_minor_versions.reload).to be_empty
    end

    it 'adds applicability when a profile is added to the catalog' do
      profile.os_minor_versions.delete_all
      catalog_profiles['standard'] = nil

      importer.import!

      expect(profile.os_minor_versions.reload.pluck(:os_minor_version)).to eq([0])
    end

    it 'leaves unchanged RHEL guides untouched' do
      allow(guide).to receive(:os_name).and_return('RHEL')

      expect(importer).not_to receive(:save_profile_os_minor_versions)
      importer.import!
    end
  end
end
