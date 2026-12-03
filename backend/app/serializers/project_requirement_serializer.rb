# 要件1件(docs/api-spec.md §3 の requirements)。見送りは時刻で持つが、
# 画面が要るのは「見送りか」だけなので真偽値で返す
class ProjectRequirementSerializer
  def initialize(requirement)
    @requirement = requirement
  end

  def as_json
    {
      id: @requirement.id,
      body: @requirement.body,
      priority: @requirement.priority,
      position: @requirement.position,
      shelved: @requirement.shelved?
    }
  end
end
