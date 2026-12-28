require "test_helper"
require "open3"

class GameEngineInstallTest < ActiveSupport::TestCase
  setup do
    @checkout = Pathname(Dir.mktmpdir)
    @engine = Pathname(Dir.mktmpdir)
    @checkout.join("bin").mkpath
    @checkout.join("game").mkpath
    FileUtils.cp Rails.root.join("bin/install-game-engine"), @checkout.join("bin")
    @checkout.join("game/VERSION.txt").write("date: Sat Jul 4\ngit: abc123\n")
    @engine.join(".dragonruby/stubs").mkpath
    @engine.join(".dragonruby/stubs/loader.js").write("new")
    @engine.join("dragonruby").write("engine")
    @engine.join("dragonruby-publish").write("publisher")
  end

  teardown { FileUtils.rm_rf([ @checkout, @engine ]) }

  test "copies the engine into the checkout, replacing an older one's stubs" do
    @engine.join("VERSION.txt").write("date: Sun Jul 5\ngit: abc123\n")
    @checkout.join("game/.dragonruby").mkpath
    @checkout.join("game/.dragonruby/stale").write("old")

    _, status = install

    assert_predicate status, :success?
    assert_equal "publisher", @checkout.join("game/dragonruby-publish").read
    assert_equal "new", @checkout.join("game/.dragonruby/stubs/loader.js").read
    assert_not @checkout.join("game/.dragonruby/stale").exist?
  end

  test "refuses an engine of another build" do
    @engine.join("VERSION.txt").write("git: def456\n")

    output, status = install

    assert_not status.success?
    assert_includes output, "def456"
    assert_not @checkout.join("game/dragonruby").exist?
  end

  test "refuses a folder without the engine" do
    @engine.join("dragonruby-publish").delete

    output, status = install

    assert_not status.success?
    assert_includes output, "dragonruby-publish is missing"
  end

  private

  def install = Open3.capture2e(@checkout.join("bin/install-game-engine").to_s, @engine.to_s)
end
