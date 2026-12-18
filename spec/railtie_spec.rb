# frozen_string_literal: true

require "spec_helper"
require "fileutils"
require "open3"
require "tmpdir"

# Boots a small Rails app in a child process, so the Rails application does not leak
# into the other specs.
RSpec.describe "EncodedIds::Railtie" do
  def boot(env:, initializers:)
    Dir.mktmpdir do |root|
      FileUtils.mkdir_p(File.join(root, "config/initializers"))
      initializers.each { |name, body| File.write(File.join(root, "config/initializers/#{name}.rb"), body) }
      script = <<~RUBY
        require "logger"
        require "rails"
        require "encoded_ids"

        class LateMiddleware
          def initialize(app) = @app = app
          def call(env) = @app.call(env)
        end

        class EarlyMiddleware < LateMiddleware; end

        # A gem railtie that loads after encoded_ids and adds middleware, like rack-attack.
        class LateRailtie < Rails::Railtie
          initializer("late.middleware") { |app| app.middleware.use LateMiddleware }
        end

        class TestApp < Rails::Application
          config.root = #{root.inspect}
          config.eager_load = false
          config.secret_key_base = "k" * 64
          config.logger = Logger.new($stdout)
          config.logger.formatter = ->(severity, _time, _prog, msg) { "\#{severity} \#{msg}\\n" }
        end

        TestApp.initialize!
        TestApp.middleware.build(->(_env) { [200, {}, []] })
        puts "salt_source=\#{EncodedIds.configuration.hashid_salt_source}"
      RUBY
      Open3.capture2e({"RAILS_ENV" => env, "HASHID_SALT" => nil}, RbConfig.ruby, "-I", File.expand_path("../lib", __dir__), "-e", script)
    end
  end

  it "does not run config/initializers before later railties" do
    output, status = boot(env: "production", initializers: {
      "order" => "Rails.application.config.middleware.insert_before LateMiddleware, EarlyMiddleware",
      "encoded_ids" => 'EncodedIds.configure { |c| c.hashid_salt = "from-initializer" }'
    })

    expect(status).to be_success, output
    expect(output).to include("salt_source=config")
  end

  it "warns in development when no salt is set" do
    output, status = boot(env: "development", initializers: {})

    expect(status).to be_success, output
    expect(output).to include("[EncodedIds] No hashid_salt configured")
  end
end
