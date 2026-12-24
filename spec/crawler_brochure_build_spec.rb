# frozen_string_literal: true

require "spec_helper"
require "json"
require "open3"
require "rbconfig"

RSpec.describe "crawler.rb SI Brochure build script" do
  let(:build_script) do
    crawler = File.read(File.expand_path("../crawler.rb", __dir__), encoding: "UTF-8")
    crawler[/build_rxl_only\.rb', <<~'RUBY'\)\n(.*?)^RUBY$/m, 1]
  end

  let(:metanorma_cli_stub) do
    <<~'RUBY'
      require "json"

      module Metanorma
        module Cli
          class Compiler
            def initialize(_file, options)
              puts JSON.generate(options)
            end
          end

          def self.start(_arguments)
            Compiler.new("document-en.adoc", { site_generate: true })
          end
        end
      end
    RUBY
  end

  let(:compile_options) do
    Dir.mktmpdir do |load_path|
      FileUtils.mkdir_p [File.join(load_path, "bundler"), File.join(load_path, "metanorma")]
      File.write File.join(load_path, "bundler", "setup.rb"), ""
      File.write File.join(load_path, "metanorma", "cli.rb"), metanorma_cli_stub
      script_path = File.join(load_path, "build_rxl_only.rb")
      File.write script_path, build_script

      output, status = Bundler.with_unbundled_env do
        Open3.capture2e(RbConfig.ruby, "-I", load_path, script_path)
      end
      raise output unless status.success?

      JSON.parse(output)
    end
  end

  it "builds only the RXL output and keeps the site options" do
    expect(compile_options).to include("extensions" => "rxl", "site_generate" => true)
  end

  it "skips content validation, so a document error cannot stop the crawl" do
    expect(compile_options).to include("novalid" => true)
  end
end
