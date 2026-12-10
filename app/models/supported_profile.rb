# frozen_string_literal: true

# Model for the SupportedProfiles view
class SupportedProfile < ApplicationRecord
  # Necessary explicit primary key, since SupportedProfile is backed by a view
  self.primary_key = :id

  belongs_to :security_guide

  searchable_by :os_major_version, %i[eq ne]
  searchable_by :title, %i[eq like]
  searchable_by :ref_id, %i[eq]
  searchable_by :security_guide_id, %i[eq in]

  sortable_by :title
  sortable_by :os_major_version
  sortable_by :os_minor_versions

  def security_guide_ref_id
    attributes['security_guide__ref_id'] || security_guide&.ref_id
  end
end
