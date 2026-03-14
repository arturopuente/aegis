class SavedQuery < ApplicationRecord
  validates :name, presence: true, uniqueness: true
  validates :sql, presence: true

  def parameterized?
    parameters.present? && parameters.any?
  end

  def render_sql(values = {})
    result = sql.dup
    (parameters || []).each do |param|
      placeholder = "{{#{param['name']}}}"
      value = values[param["name"]] || param["default"]
      result.gsub!(placeholder, value.to_s)
    end
    result
  end

  def parameter_definitions
    (parameters || []).map do |p|
      {
        name: p["name"],
        type: p["type"] || "string",
        default: p["default"],
        values: p["values"]
      }
    end
  end
end
