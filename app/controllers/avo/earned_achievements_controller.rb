class Avo::EarnedAchievementsController < Avo::ResourcesController
  before_action :refuse_changes, only: %i[new create edit update destroy]

  private
    def refuse_changes
      redirect_to resources_earned_achievements_path, alert: "Earned achievements are read-only."
    end
end
