module S3
  class PathResolver
    MAX_OBJECTS = 10_000

    def initialize(location)
      @location = location
    end

    def resolve
      return nil if @location.blank?

      uri = URI.parse(@location)
      bucket = uri.host
      prefix = uri.path.sub(%r{\A/}, "")

      file_count = 0
      total_size = 0
      next_token = nil

      loop do
        params = { bucket: bucket, prefix: prefix }
        params[:continuation_token] = next_token if next_token
        resp = client.list_objects_v2(**params)

        resp.contents&.each do |obj|
          file_count += 1
          total_size += obj.size
        end

        next_token = resp.next_continuation_token
        break unless resp.is_truncated && file_count < MAX_OBJECTS
      end

      {
        location: @location,
        bucket: bucket,
        prefix: prefix,
        file_count: file_count,
        total_size_bytes: total_size,
        capped: file_count >= MAX_OBJECTS
      }
    rescue => e
      Rails.logger.warn "S3 path resolve failed for #{@location}: #{e.message}"
      { location: @location, error: e.message }
    end

    private

    def client
      @client ||= Aws::S3::Client.new
    end
  end
end
