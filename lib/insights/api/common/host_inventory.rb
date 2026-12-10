# frozen_string_literal: true

require 'uri'
require 'json'

module Insights
  module Api
    module Common
      # Client for the Insights Host Inventory HTTP API.
      class HostInventory
        PER_PAGE = 100
        # Safety valve against runaway pagination (e.g. a misbehaving HBI that
        # keeps returning full pages). MAX_PAGES * PER_PAGE = 10k hosts; reaching
        # it logs a warning rather than truncating silently.
        MAX_PAGES = 100

        def initialize(account: nil, url: Settings.endpoints.host_inventory.url,
                       b64_identity: nil)
          @url = "#{URI.parse(url)}#{Settings.path_prefix}/inventory/v1/hosts"
          @account = account
          @b64_identity = b64_identity || account&.b64_identity
        end

        def hosts
          get
        end

        def operating_systems(host_ids)
          valid_ids = host_ids.select { |id| id.is_a?(String) && UUID.validate(id) }.uniq
          valid_ids.each_slice(PER_PAGE).with_object({}) do |ids, result|
            result.merge!(operating_systems_for_page(ids))
          end
        end

        def host_ids_by_tags(tags)
          each_host_page(tags).flat_map { |page| page.map { |h| h['id'] } }
        end

        private

        def operating_systems_for_page(ids)
          path = "/#{ids.map { |id| URI.encode_www_form_component(id) }.join(',')}/system_profile"
          results = get(path, params: { per_page: PER_PAGE })['results']
          return {} unless results.is_a?(Array)

          results.filter_map { |host| valid_host_os(host, ids) }.to_h
        end

        def valid_host_os(host, ids)
          return unless host.is_a?(Hash) && ids.include?(host['id'])
          return unless host['system_profile'].is_a?(Hash)

          os = host['system_profile']['operating_system']
          [host['id'], os] if os.is_a?(Hash)
        end

        # Yields each page of HBI results until a short (final) page is reached.
        # The short page is yielded before stopping, so every response is
        # processed. Capped at MAX_PAGES; hitting the cap logs a warning.
        def each_host_page(tags)
          return enum_for(:each_host_page, tags) unless block_given?

          (1..MAX_PAGES).each do |page|
            results = fetch_host_page(tags, page)
            yield results
            break if results.size < PER_PAGE

            warn_pagination_cap if page == MAX_PAGES
          end
        end

        def warn_pagination_cap
          Rails.logger.warn(
            "[HostInventory] host_ids_by_tags hit MAX_PAGES (#{MAX_PAGES}); results truncated"
          )
        end

        def fetch_host_page(tags, page)
          query = Faraday::FlatParamsEncoder.encode(tags: Array(tags), per_page: PER_PAGE, page: page)
          get("?#{query}").dig('results') || []
        end

        def get(path = '', params: {}, headers: { 'X-RH-IDENTITY': @b64_identity })
          JSON.parse(Platform.connection.get("#{@url}#{path}", params, headers).body)
        end
      end
    end
  end
end
