module Athena
  class WorkgroupStats
    def list_workgroups
      results = []
      next_token = nil

      loop do
        resp = client.list_work_groups(next_token: next_token)
        results.concat(resp.work_groups.map { |wg|
          { name: wg.name, state: wg.state, description: wg.description }
        })
        next_token = resp.next_token
        break unless next_token
      end

      results.sort_by { |wg| wg[:name] }
    end

    private

    def client
      @client ||= Aws::Athena::Client.new
    end
  end
end
