require "test_helper"
require "open3"

class HotcellImageTest < ActiveSupport::TestCase
  setup do
    @checkout = Pathname(Dir.mktmpdir)
    @doubles = Pathname(Dir.mktmpdir)
    @calls = @doubles.join("calls")
    write "hotcell/Dockerfile", "FROM scratch\n"
    write "hotcell/operations/resize.rb", "resize\n"
    write "config/deploy.yml", "service: example\n"
    write "README.md", "hello\n"
    @checkout.join("bin").mkpath
    FileUtils.cp [ Rails.root.join("bin/hotcell-image-tag"), Rails.root.join("bin/deploy-hotcell") ], @checkout.join("bin")
    executable @checkout.join("bin/kamal"), <<~SH
      set -e
      echo "kamal $1 $2" >> #{@calls}
      if [ "$2" = details ]; then cat #{@doubles.join("details")}; fi
      if [ "$2" = exec ]; then exit "${HEALTH_WAIT_STATUS:-0}"; fi
    SH
    executable @doubles.join("docker"), <<~SH
      echo "docker $1" >> #{@calls}
      if [ "$1" = build ]; then tar -tf - > #{@doubles.join("context")}; fi
    SH
    git "init", "-q"
    commit
  end

  teardown { FileUtils.rm_rf([ @checkout, @doubles ]) }

  test "the configured image carries the tag" do
    deploy = ActiveSupport::ConfigurationFile.parse(Rails.root.join("config/deploy.yml"))
    tag, = Open3.capture2(Rails.root.join("bin/hotcell-image-tag").to_s)

    assert_equal "ghcr.io/kcdragon/authentication-hell-hotcell:#{tag.strip}", deploy.dig("accessories", "active_storage", "image")
  end

  test "the tag changes with the cell or the deploy config, and nothing else" do
    original = tag

    write "README.md", "changed\n"
    commit
    assert_equal original, tag

    write "hotcell/operations/resize.rb", "changed\n"
    commit
    changed_cell = tag
    assert_not_equal original, changed_cell

    write "config/deploy.yml", "service: changed\n"
    commit
    assert_not_equal changed_cell, tag
  end

  test "leaves a healthy cell on the current image alone" do
    assert_predicate deploy_with(status: "Up 3 days (healthy)"), :success?
    assert_equal [ "kamal accessory details" ], calls
  end

  test "waits for a starting cell without rebooting it" do
    assert_predicate deploy_with(status: "Up 3 seconds (health: starting)"), :success?
    assert_equal [ "kamal accessory details", "kamal server exec" ], calls
  end

  test "replaces an unhealthy cell, one on another image, and a missing one" do
    replacement = [ "kamal accessory details", "docker build", "docker push", "kamal accessory reboot", "kamal server exec" ]

    assert_predicate deploy_with(status: "Up 3 days (unhealthy)"), :success?
    assert_equal replacement, calls

    assert_predicate deploy_with(status: "Up 3 days (healthy)", image_tag: "latest"), :success?
    assert_equal replacement, calls

    assert_predicate deploy_with(details: "CONTAINER ID   IMAGE\n"), :success?
    assert_equal replacement, calls
  end

  test "fails when the cell never becomes healthy" do
    assert_not deploy_with(status: "Up 3 days (unhealthy)", env: { "HEALTH_WAIT_STATUS" => "1" }).success?
  end

  test "stops without a reboot when it can't read the cell's status" do
    @doubles.join("details").delete if @doubles.join("details").exist?

    assert_not run_deploy.success?
    assert_equal [ "kamal accessory details" ], calls
  end

  test "builds only committed files" do
    write "hotcell/operations/untracked.rb", "untracked\n"

    assert_predicate deploy_with(status: "Up 3 days (healthy)", image_tag: "latest"), :success?
    context = @doubles.join("context").read
    assert_includes context, "operations/resize.rb"
    assert_not_includes context, "untracked.rb"
  end

  test "refuses uncommitted changes to tracked files" do
    write "hotcell/operations/resize.rb", "uncommitted\n"

    assert_not deploy_with(status: "Up 3 days (healthy)").success?
    assert_empty calls
  end

  private

  def write(path, content)
    file = @checkout.join(path)
    file.dirname.mkpath
    file.write(content)
  end

  def executable(path, script)
    path.write("#!/bin/sh\n#{script}")
    path.chmod(0o755)
  end

  def git(*arguments)
    identity = [ "-c", "user.name=Test", "-c", "user.email=test@example.com", "-c", "commit.gpgsign=false" ]
    output, status = Open3.capture2e("git", *identity, *arguments, chdir: @checkout.to_s)
    assert_predicate status, :success?, output
  end

  def commit
    git "add", "-A"
    git "commit", "-qm", "Change"
  end

  def tag = Open3.capture2(@checkout.join("bin/hotcell-image-tag").to_s).first.strip

  def deploy_with(status: nil, image_tag: tag, details: nil, env: {})
    details ||= "abc   ghcr.io/kcdragon/authentication-hell-hotcell:#{image_tag}   \"hotcell\"   #{status}\n"
    @doubles.join("details").write(details)
    @calls.delete if @calls.exist?
    run_deploy(env)
  end

  def run_deploy(env = {})
    path = "#{@doubles}:#{ENV["PATH"]}"
    Open3.capture2e(env.merge("PATH" => path), @checkout.join("bin/deploy-hotcell").to_s).last
  end

  def calls = @calls.exist? ? @calls.readlines(chomp: true) : []
end
