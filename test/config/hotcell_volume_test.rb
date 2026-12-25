require "test_helper"

class HotcellVolumeTest < ActiveSupport::TestCase
  test "the app and its cell share a socket volume that no other app on the host mounts" do
    deploy = ActiveSupport::ConfigurationFile.parse(Rails.root.join("config/deploy.yml"))
    app_volume = volume_mounted_at("/run/hotcell/active_storage", deploy["volumes"])
    cell_volume = volume_mounted_at("/run/hotcell/cell", deploy.dig("accessories", "active_storage", "volumes"))

    assert_equal cell_volume, app_volume
    assert app_volume.start_with?("#{deploy["service"]}-"), "#{app_volume} isn't prefixed with the app's name"
  end

  private

  def volume_mounted_at(path, volumes)
    volumes.map { it.split(":") }.find { |_, target| target == path }&.first
  end
end
