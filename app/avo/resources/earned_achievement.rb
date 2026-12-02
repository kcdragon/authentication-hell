class Avo::Resources::EarnedAchievement < Avo::BaseResource
  self.title = :achievement_key
  self.visible_on_sidebar = false

  def fields
    field :id, as: :id
    field :achievement, as: :text do
      achievement = record.achievement
      "#{achievement.emoji} #{achievement.name}" if achievement
    end
    field :achievement_key, as: :text, readonly: true
    field :user, as: :belongs_to, readonly: true
    field :created_at, as: :date_time, name: "Earned at", readonly: true
  end
end
