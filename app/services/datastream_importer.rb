# frozen_string_literal: true

# This class imports pre-parsed datastream info into the compliance DB
class DatastreamImporter
  include ::Xccdf::Util
  include ::Xccdf::Datastreams

  def initialize(datastream_filename)
    @supported_ssg = supported_ssg_for(datastream_filename)
    @op_security_guide = op_datastream_file(datastream_filename).benchmark
    validate_supported_ssg!
    @op_profiles = @op_security_guide.profiles
    @op_rule_groups = @op_security_guide.groups
    @op_rules = @op_security_guide.rules
    @op_value_definitions = @op_security_guide.values
    @op_rule_references = @op_security_guide.rule_references.reject { |rr| rr.label.empty? }
  end

  def import!
    ::SecurityGuide.transaction do
      save_all_security_guide_info
    end
  end

  private

  def validate_supported_ssg!
    return unless @supported_ssg
    return if @supported_ssg.ref_id == @op_security_guide.id && @supported_ssg.version == @op_security_guide.version

    raise ArgumentError, 'Datastream benchmark does not match supported content metadata'
  end

  def supported_ssg_for(filename)
    label = File.basename(filename, '.xml')
    return unless label.include?(':')

    SupportedSsg.all(true).find { |ssg| ssg.id == label } ||
      raise(ArgumentError, 'Datastream has no matching supported content metadata')
  end
end
