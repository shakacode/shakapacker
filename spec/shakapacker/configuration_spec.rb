require_relative "spec_helper_initializer"
require "tempfile"
require "tmpdir"
require "stringio"
require "fileutils"

describe "Shakapacker::Configuration" do
  ROOT_PATH = Pathname.new(File.expand_path("./test_app", __dir__))

  context "with standard shakapacker.yml" do
    let(:config) do
      Shakapacker::Configuration.new(
        root_path: ROOT_PATH,
        config_path: Pathname.new(File.expand_path("./test_app/config/shakapacker.yml", __dir__)),
        env: "production"
      )
    end

    it "#source_path returns correct path" do
      source_path = File.expand_path File.join(File.dirname(__FILE__), "./test_app/app/javascript").to_s

      expect(config.source_path.to_s).to eq source_path
    end

    it "#source_entry_path returns correct path" do
      source_entry_path = File.expand_path File.join(File.dirname(__FILE__), "./test_app/app/javascript", "entrypoints").to_s

      expect(config.source_entry_path.to_s).to eq source_entry_path
    end

    it "#public_root_path returns correct path" do
      public_root_path = File.expand_path File.join(File.dirname(__FILE__), "./test_app/public").to_s

      expect(config.public_path.to_s).to eq public_root_path
    end

    it "#public_output_path returns correct path" do
      public_output_path = File.expand_path File.join(File.dirname(__FILE__), "./test_app/public/packs").to_s

      expect(config.public_output_path.to_s).to eq public_output_path
    end

    it "#public_manifest_path returns correct path" do
      public_manifest_path = File.expand_path File.join(File.dirname(__FILE__), "./test_app/public/packs", "manifest.json").to_s

      expect(config.public_manifest_path.to_s).to eq public_manifest_path
    end

    it "#manifest_path returns correct path" do
      manifest_path = File.expand_path File.join(File.dirname(__FILE__), "./test_app/public/packs", "manifest.json").to_s

      expect(config.manifest_path.to_s).to eq manifest_path
    end

    it "#cache_path returns correct path" do
      cache_path = File.expand_path File.join(File.dirname(__FILE__), "./test_app/tmp/shakapacker").to_s

      expect(config.cache_path.to_s).to eq cache_path
    end

    describe "#data" do
      it "is publicly accessible" do
        expect(config).to respond_to(:data)
      end

      it "returns a hash with symbolized keys" do
        data = config.data
        expect(data).to be_a(Hash)
        expect(data.keys).to all(be_a(Symbol))
      end

      it "returns configuration from shakapacker.yml" do
        data = config.data
        expect(data[:source_path]).to eq("app/javascript")
        expect(data[:public_output_path]).to eq("packs")
      end

      it "returns frozen hash to prevent mutations" do
        expect(config.data).to be_frozen
      end
    end

    it "#private_output_path returns correct path" do
      private_output_path = File.expand_path File.join(File.dirname(__FILE__), "./test_app/ssr-generated").to_s

      expect(config.private_output_path.to_s).to eq private_output_path
    end

    it "#private_output_path returns nil for empty string" do
      test_config = Tempfile.new(["shakapacker", ".yml"])
      test_config.write(<<~YAML)
        test:
          source_path: app/javascript
          source_entry_path: entrypoints
          public_root_path: public
          public_output_path: packs
          private_output_path: ""
      YAML
      test_config.rewind

      config = Shakapacker::Configuration.new(
        root_path: ROOT_PATH,
        config_path: Pathname.new(test_config.path),
        env: "test"
      )

      expect(config.private_output_path).to be_nil

      test_config.close
      test_config.unlink
    end

    it "validates private_output_path is different from public_output_path" do
      # Create a test config file with same paths
      test_config = Tempfile.new(["shakapacker", ".yml"])
      test_config.write(<<~YAML)
        test:
          source_path: app/javascript
          source_entry_path: entrypoints
          public_root_path: public
          public_output_path: packs
          private_output_path: public/packs
      YAML
      test_config.rewind

      expect {
        Shakapacker::Configuration.new(
          root_path: ROOT_PATH,
          config_path: Pathname.new(test_config.path),
          env: "test"
        ).private_output_path
      }.to raise_error(/private_output_path and public_output_path must be different/)

      test_config.close
      test_config.unlink
    end

    it "validates paths with relative .. correctly" do
      # Test that paths with .. that resolve to the same location are caught
      test_config = Tempfile.new(["shakapacker", ".yml"])
      test_config.write(<<~YAML)
        test:
          source_path: app/javascript
          source_entry_path: entrypoints
          public_root_path: public
          public_output_path: packs
          private_output_path: public/../public/packs
      YAML
      test_config.rewind

      expect {
        Shakapacker::Configuration.new(
          root_path: ROOT_PATH,
          config_path: Pathname.new(test_config.path),
          env: "test"
        ).private_output_path
      }.to raise_error(/private_output_path and public_output_path must be different/)

      test_config.close
      test_config.unlink
    end

    it "allows different paths correctly" do
      # Test that different paths are allowed
      test_config = Tempfile.new(["shakapacker", ".yml"])
      test_config.write(<<~YAML)
        test:
          source_path: app/javascript
          source_entry_path: entrypoints
          public_root_path: public
          public_output_path: packs
          private_output_path: ssr-bundles
      YAML
      test_config.rewind

      config = Shakapacker::Configuration.new(
        root_path: ROOT_PATH,
        config_path: Pathname.new(test_config.path),
        env: "test"
      )

      expect { config.private_output_path }.not_to raise_error
      expect(config.private_output_path.to_s).to end_with("ssr-bundles")

      test_config.close
      test_config.unlink
    end

    it "validates only once even with multiple calls" do
      # Test that validation flag prevents redundant validations
      config = Shakapacker::Configuration.new(
        root_path: ROOT_PATH,
        config_path: Pathname.new(File.expand_path("./test_app/config/shakapacker.yml", __dir__)),
        env: "test"
      )

      # Multiple calls should return the same path
      path1 = config.private_output_path
      path2 = config.private_output_path

      expect(path1).to eq(path2)
      expect(path1.to_s).to end_with("ssr-generated")
    end

    it "#additional_paths returns correct path" do
      expect(config.additional_paths).to eq ["app/assets", "/etc/yarn", "some.config.js", "app/elm"]
    end

    describe "#cache_manifest?" do
      it "returns true in production environment" do
        expect(config.cache_manifest?).to be true
      end

      it "returns false in development environment" do
        with_rails_env("development") do
          expect(Shakapacker.config.cache_manifest?).to be false
        end
      end

      it "returns false in test environment" do
        with_rails_env("test") do
          expect(Shakapacker.config.cache_manifest?).to be false
        end
      end
    end

    describe "#compile?" do
      it "returns false in production environment" do
        expect(config.compile?).to be false
      end

      it "returns true in development environment" do
        with_rails_env("development") do
          expect(Shakapacker.config.compile?).to be true
        end
      end

      it "returns true in test environment" do
        with_rails_env("test") do
          expect(Shakapacker.config.compile?).to be true
        end
      end
    end

    describe "#nested_entries?" do
      it "returns false in production environment" do
        expect(config.nested_entries?).to be false
      end

      it "returns false in development environment" do
        with_rails_env("development") do
          expect(Shakapacker.config.nested_entries?).to be false
        end
      end

      it "returns false in test environment" do
        with_rails_env("test") do
          expect(Shakapacker.config.nested_entries?).to be false
        end
      end
    end

    describe "#ensure_consistent_versioning?" do
      it "returns true in production environment" do
        expect(config.ensure_consistent_versioning?).to be true
      end

      it "returns true in development environment" do
        with_rails_env("development") do
          expect(Shakapacker.config.ensure_consistent_versioning?).to be true
        end
      end

      it "returns true in test environment" do
        with_rails_env("test") do
          expect(Shakapacker.config.ensure_consistent_versioning?).to be true
        end
      end
    end

    describe "#shakapacker_precompile?" do
      before :each do
        ENV.delete("SHAKAPACKER_PRECOMPILE")
      end

      subject { config.shakapacker_precompile? }

      it "returns true when SHAKAPACKER_PRECOMPILE is unset" do
        is_expected.to be true
      end

      it "returns false when SHAKAPACKER_PRECOMPILE sets to no" do
        ENV["SHAKAPACKER_PRECOMPILE"] = "no"
        is_expected.to be false
      end

      it "returns true when SHAKAPACKER_PRECOMPILE sets to yes" do
        ENV["SHAKAPACKER_PRECOMPILE"] = "yes"
        is_expected.to be true
      end

      it "returns false when SHAKAPACKER_PRECOMPILE sets to false" do
        ENV["SHAKAPACKER_PRECOMPILE"] = "false"
        is_expected.to be false
      end

      it "returns true when SHAKAPACKER_PRECOMPILE sets to true" do
        ENV["SHAKAPACKER_PRECOMPILE"] = "true"
        is_expected.to be true
      end

      it "returns false when SHAKAPACKER_PRECOMPILE sets to n" do
        ENV["SHAKAPACKER_PRECOMPILE"] = "n"
        is_expected.to be false
      end

      it "returns true when SHAKAPACKER_PRECOMPILE sets to y" do
        ENV["SHAKAPACKER_PRECOMPILE"] = "y"
        is_expected.to be true
      end

      it "returns false when SHAKAPACKER_PRECOMPILE sets to f" do
        ENV["SHAKAPACKER_PRECOMPILE"] = "f"
        is_expected.to be false
      end

      it "returns true when SHAKAPACKER_PRECOMPILE sets to t" do
        ENV["SHAKAPACKER_PRECOMPILE"] = "t"
        is_expected.to be true
      end
    end

    describe "#integrity" do
      it "contains the key :enabled" do
        expect(config.integrity).to have_key(:enabled)
      end

      it "contains the key :hash_functions" do
        expect(config.integrity).to have_key(:hash_functions)
      end

      it "contains the key :cross_origin" do
        expect(config.integrity).to have_key(:cross_origin)
      end

      it "is by default disabled" do
        expect(config.integrity[:enabled]).to be false
      end

      it "returns default cross_origin configuration" do
        expect(config.integrity[:cross_origin]).to eq "anonymous"
      end

      it "returns default hash_functions" do
        expect(config.integrity[:hash_functions]).to eq ["sha384"]
      end
    end
  end

  context "with shakapacker config file containing integrity" do
    let(:config) do
      Shakapacker::Configuration.new(
        root_path: ROOT_PATH,
        config_path: Pathname.new(File.expand_path("./test_app/config/shakapacker_integrity.yml", __dir__)),
        env: "production"
      )
    end

    it "has integrity enabled" do
      expect(config.integrity[:enabled]).to be true
    end

    it "has all hash functions set" do
      expect(config.integrity[:hash_functions]).to eq ["sha256", "sha384", "sha512"]
    end

    it "has cross_origin set to use-credentials" do
      expect(config.integrity[:cross_origin]).to eq "use-credentials"
    end
  end

  context "with shakapacker config file containing public_output_path entry" do
    config = Shakapacker::Configuration.new(
      root_path: ROOT_PATH,
      config_path: Pathname.new(File.expand_path("./test_app/config/shakapacker_public_root.yml", __dir__)),
      env: "production"
    )

    it "#public_output_path returns correct path" do
      expected_public_output_path = File.expand_path File.join(File.dirname(__FILE__), "./public/packs").to_s

      expect(config.public_output_path.to_s).to eq expected_public_output_path
    end
  end

  context "with shakapacker config file containing manifest_path entry" do
    config = Shakapacker::Configuration.new(
      root_path: ROOT_PATH,
      config_path: Pathname.new(File.expand_path("./test_app/config/shakapacker_manifest_path.yml", __dir__)),
      env: "production"
    )

    it "#manifest_path returns correct expected value" do
      expected_manifest_path = File.expand_path File.join(File.dirname(__FILE__), "./test_app/app/javascript", "manifest.json").to_s

      expect(config.manifest_path.to_s).to eq expected_manifest_path
    end
  end

  context "with shakapacker_precompile entry set to false" do
    describe "#shakapacker_precompile?" do
      before :each do
        ENV.delete("SHAKAPACKER_PRECOMPILE")
      end

      let(:config) {
        Shakapacker::Configuration.new(
          root_path: ROOT_PATH,
          config_path: Pathname.new(File.expand_path("./test_app/config/shakapacker_no_precompile.yml", __dir__)),
          env: "production"
        )
      }

      subject { config.shakapacker_precompile? }

      it "returns false with unset SHAKAPACKER_PRECOMPILE" do
        expect(subject).to be false
      end

      it "returns true with SHAKAPACKER_PRECOMPILE set to true" do
        ENV["SHAKAPACKER_PRECOMPILE"] = "true"
        expect(subject).to be true
      end

      it "returns false with SHAKAPACKER_PRECOMPILE set to nil" do
        ENV["SHAKAPACKER_PRECOMPILE"] = nil
        expect(subject).to be false
      end
    end
  end

  context "with shakapacker config file containing invalid path" do
    config = Shakapacker::Configuration.new(
      root_path: ROOT_PATH,
      config_path: Pathname.new(File.expand_path("./test_app/config/invalid_path.yml", __dir__)),
      env: "default"
    )

    it "#shakapacker_precompile? returns false" do
      expect(config.shakapacker_precompile?).to be false
    end
  end

  context "with shakapacker config file with defaults fallback" do
    let(:config) do
      Shakapacker::Configuration.new(
        root_path: ROOT_PATH,
        config_path: Pathname.new(File.expand_path("./test_app/config/shakapacker_defaults_fallback.yml", __dir__)),
        env: "default"
      )
    end

    it "#cache_manifest? falls back to 'default' config from bundled file" do
      expect(config.cache_manifest?).to be false
    end

    it "#shakapacker_precompile? uses 'default' config from custom file" do
      expect(config.shakapacker_precompile?).to be false
    end
  end

  context "falls back to bundled production config for custom environments" do
    let(:config) do
      Shakapacker::Configuration.new(
        root_path: ROOT_PATH,
        config_path: Pathname.new(File.expand_path("./test_app/config/shakapacker_defaults_fallback.yml", __dir__)),
        env: "staging"
      )
    end

    it "#cache_manifest? falls back to 'production' config from bundled file" do
      expect(config.cache_manifest?).to be true
    end

    it "#shakapacker_precompile? use 'staging' config from custom file" do
      expect(config.shakapacker_precompile?).to be false
    end
  end

  context "#source_entry_path" do
    let(:config) do
      Shakapacker::Configuration.new(
        root_path: ROOT_PATH,
        config_path: Pathname.new(File.expand_path("./test_app/config/shakapacker.yml", __dir__)),
        env: "production"
      )
    end

    it "returns correct path with source_entry_path starting with 'extra_path'" do
      allow(config).to receive(:fetch).with(:source_path).and_return("the_source_path")
      allow(config).to receive(:fetch).with(:source_entry_path).and_return("extra_path")

      actual = config.source_entry_path.to_s
      expected = "#{config.source_path.to_s}/extra_path"

      expect(actual).to eq(expected)
    end

    it "returns correct path with source_entry_path starting with /" do
      allow(config).to receive(:fetch).with(:source_path).and_return("the_source_path")
      allow(config).to receive(:fetch).with(:source_entry_path).and_return("/")

      actual = config.source_entry_path.to_s
      expected = config.source_path.to_s

      expect(actual).to eq(expected)
    end

    it "returns correct path with source_entry_path starting with /extra_path" do
      allow(config).to receive(:fetch).with(:source_path).and_return("the_source_path")
      allow(config).to receive(:fetch).with(:source_entry_path).and_return("/extra_path")

      actual = config.source_entry_path.to_s
      expected = "#{config.source_path.to_s}/extra_path"

      expect(actual).to eq(expected)
    end
  end

  describe "#asset_host" do
    let(:config) do
      Shakapacker::Configuration.new(
        root_path: ROOT_PATH,
        config_path: Pathname.new(File.expand_path("./test_app/config/shakapacker.yml", __dir__)),
        env: "production"
      )
    end

    it "returns the value of SHAKAPACKER_ASSET_HOST if set" do
      expect(ENV).to receive(:fetch).with("SHAKAPACKER_ASSET_HOST", nil).and_return("custom_host.abc")

      expect(config.asset_host).to eq "custom_host.abc"
    end

    context "without SHAKAPACKER_ASSET_HOST set" do
      it "returns asset_host in shakapacker.yml if set" do
        expect(config).to receive(:fetch).with(:asset_host).and_return("value-in-config-file.com")
        expect(ENV).to receive(:fetch).with("SHAKAPACKER_ASSET_HOST", "value-in-config-file.com").and_return("value-in-config-file.com")

        expect(config.asset_host).to eq "value-in-config-file.com"
      end

      context "without asset_host set in the shakapacker.yml" do
        it "returns ActionController::Base.helpers.compute_asset_host if SHAKAPACKER_ASSET_HOST is not set" do
          expect(config).to receive(:fetch).with(:asset_host).and_return(nil)
          expect(ActionController::Base.helpers).to receive(:compute_asset_host).and_return("domain.abc")
          allow(ENV).to receive(:fetch).with("SHAKAPACKER_ASSET_HOST", "domain.abc").and_return("domain.abc")

          expect(config.asset_host).to eq "domain.abc"
        end

        context "without ActionController::Base.helpers.compute_asset_host returning any value" do
          it "returns nil" do
            expect(ENV).to receive(:fetch).with("SHAKAPACKER_ASSET_HOST", nil).and_return(nil)

            expect(config.asset_host).to be nil
          end
        end
      end
    end
  end

  describe "#javascript_transpiler" do
    # javascript_transpiler defaults through rspack?, which gives SHAKAPACKER_ASSETS_BUNDLER
    # precedence over the YAML file, so an ambient value would silently replace what these
    # examples assert.
    around do |example|
      previous = ENV["SHAKAPACKER_ASSETS_BUNDLER"]
      ENV.delete("SHAKAPACKER_ASSETS_BUNDLER")
      example.run
    ensure
      if previous.nil?
        ENV.delete("SHAKAPACKER_ASSETS_BUNDLER")
      else
        ENV["SHAKAPACKER_ASSETS_BUNDLER"] = previous
      end
    end

    context "with javascript_transpiler set in config" do
      let(:config) do
        Shakapacker::Configuration.new(
          root_path: ROOT_PATH,
          config_path: Pathname.new(File.expand_path("./test_app/config/shakapacker.yml", __dir__)),
          env: "production"
        )
      end

      it "returns the configured javascript_transpiler" do
        allow(config).to receive(:fetch).and_call_original
        allow(config).to receive(:fetch).with(:javascript_transpiler).and_return("swc")
        allow(config).to receive(:fetch).with(:webpack_loader).and_return(nil)
        expect(config.javascript_transpiler).to eq "swc"
      end
    end

    context "with webpack_loader set in config (fallback)" do
      let(:config) do
        Shakapacker::Configuration.new(
          root_path: ROOT_PATH,
          config_path: Pathname.new(File.expand_path("./test_app/config/shakapacker.yml", __dir__)),
          env: "production"
        )
      end

      it "falls back to webpack_loader when javascript_transpiler is not set" do
        allow(config).to receive(:fetch).and_call_original
        allow(config).to receive(:fetch).with(:javascript_transpiler).and_return(nil)
        allow(config).to receive(:fetch).with(:webpack_loader).and_return("esbuild")
        expect(config.javascript_transpiler).to eq "esbuild"
      end
    end

    context "with neither javascript_transpiler nor webpack_loader set" do
      let(:config) do
        Shakapacker::Configuration.new(
          root_path: ROOT_PATH,
          config_path: Pathname.new(File.expand_path("./test_app/config/shakapacker.yml", __dir__)),
          env: "production"
        )
      end

      it "defaults to 'babel'" do
        allow(config).to receive(:fetch).and_call_original
        allow(config).to receive(:fetch).with(:javascript_transpiler).and_return(nil)
        allow(config).to receive(:fetch).with(:webpack_loader).and_return(nil)
        allow(config).to receive(:fetch).with(:assets_bundler).and_return(nil)
        expect(config.javascript_transpiler).to eq "babel"
      end
    end

    context "with bundled-default SWC and no app transpiler key" do
      let(:app_root) { Pathname.new(Dir.mktmpdir) }
      let(:config_path) { app_root.join("config/shakapacker.yml") }
      let(:config) do
        Shakapacker::Configuration.new(
          root_path: app_root,
          config_path: config_path,
          env: "test"
        )
      end

      before do
        FileUtils.mkdir_p(config_path.dirname)
      end

      after do
        FileUtils.rm_rf(app_root)
      end

      def write_config(contents)
        File.write(config_path, contents)
      end

      def write_package_json(dev_dependencies)
        File.write(app_root.join("package.json"), JSON.generate({ "devDependencies" => dev_dependencies }))
      end

      it "falls back to Babel for webpack when swc-loader is missing and Babel is present" do
        write_config(<<~YAML)
          test:
            source_path: app/javascript
            source_entry_path: entrypoints
            public_root_path: public
            public_output_path: packs
            assets_bundler: webpack
        YAML
        write_package_json(
          "babel-loader" => "^10.0.0",
          "@babel/core" => "^7.0.0"
        )

        expect($stderr).to receive(:puts).with(/Shakapacker defaults to SWC.*Babel was detected/)
        expect(config.javascript_transpiler).to eq("babel")
      end

      it "prints the implicit Babel fallback warning only once across repeated calls" do
        write_config(<<~YAML)
          test:
            source_path: app/javascript
            source_entry_path: entrypoints
            public_root_path: public
            public_output_path: packs
            assets_bundler: webpack
        YAML
        write_package_json(
          "babel-loader" => "^10.0.0",
          "@babel/core" => "^7.0.0"
        )

        expect($stderr).to receive(:puts).with(/Shakapacker defaults to SWC.*Babel was detected/).once
        expect(config.javascript_transpiler).to eq("babel")
        expect(config.javascript_transpiler).to eq("babel")
      end

      it "keeps bundled-default SWC for webpack when swc-loader is installed" do
        write_config(<<~YAML)
          test:
            source_path: app/javascript
            source_entry_path: entrypoints
            public_root_path: public
            public_output_path: packs
            assets_bundler: webpack
        YAML
        write_package_json(
          "@swc/core" => "^1.0.0",
          "swc-loader" => "^0.2.0",
          "babel-loader" => "^10.0.0"
        )

        expect($stderr).not_to receive(:puts).with(/Shakapacker defaults to SWC/)
        expect(config.javascript_transpiler).to eq("swc")
      end

      it "preserves explicit SWC when only Babel is installed" do
        write_config(<<~YAML)
          test:
            source_path: app/javascript
            source_entry_path: entrypoints
            public_root_path: public
            public_output_path: packs
            assets_bundler: webpack
            javascript_transpiler: swc
        YAML
        write_package_json(
          "babel-loader" => "^10.0.0",
          "@babel/core" => "^7.0.0"
        )

        expect($stderr).not_to receive(:puts).with(/Shakapacker defaults to SWC/)
        expect(config.javascript_transpiler).to eq("swc")
      end

      it "preserves explicit webpack_loader when bundled defaults include SWC" do
        write_config(<<~YAML)
          test:
            source_path: app/javascript
            source_entry_path: entrypoints
            public_root_path: public
            public_output_path: packs
            assets_bundler: webpack
            webpack_loader: babel
        YAML
        write_package_json(
          "babel-loader" => "^10.0.0",
          "@babel/core" => "^7.0.0"
        )

        expect($stderr).to receive(:puts).with(/DEPRECATION WARNING.*webpack_loader.*deprecated.*javascript_transpiler/)
        expect(config.javascript_transpiler).to eq("babel")
      end

      it "treats blank webpack_loader as implicit and falls back to Babel" do
        write_config(<<~YAML)
          test:
            source_path: app/javascript
            source_entry_path: entrypoints
            public_root_path: public
            public_output_path: packs
            assets_bundler: webpack
            webpack_loader:
        YAML
        write_package_json(
          "babel-loader" => "^10.0.0",
          "@babel/core" => "^7.0.0"
        )

        expect($stderr).to receive(:puts).with(/Shakapacker defaults to SWC.*Babel was detected/)
        expect(config.javascript_transpiler).to eq("babel")
      end

      it "treats blank javascript_transpiler as implicit and falls back to Babel" do
        write_config(<<~YAML)
          test:
            source_path: app/javascript
            source_entry_path: entrypoints
            public_root_path: public
            public_output_path: packs
            assets_bundler: webpack
            javascript_transpiler:
        YAML
        write_package_json(
          "babel-loader" => "^10.0.0",
          "@babel/core" => "^7.0.0"
        )

        expect($stderr).to receive(:puts).with(/Shakapacker defaults to SWC.*Babel was detected/)
        expect(config.javascript_transpiler).to eq("babel")
      end

      it "treats non-string webpack_loader as implicit and falls back to Babel" do
        write_config(<<~YAML)
          test:
            source_path: app/javascript
            source_entry_path: entrypoints
            public_root_path: public
            public_output_path: packs
            assets_bundler: webpack
            webpack_loader: 123
        YAML
        write_package_json(
          "babel-loader" => "^10.0.0",
          "@babel/core" => "^7.0.0"
        )

        expect($stderr).to receive(:puts).with(/Shakapacker defaults to SWC.*Babel was detected/)
        expect(config.javascript_transpiler).to eq("babel")
      end

      it "detects Babel dependencies from the configured JavaScript package root" do
        write_config(<<~YAML)
          test:
            source_path: client/app/javascript
            source_entry_path: entrypoints
            public_root_path: public
            public_output_path: packs
            assets_bundler: webpack
        YAML
        FileUtils.mkdir_p(app_root.join("client"))
        File.write(
          app_root.join("client/package.json"),
          JSON.generate({ "devDependencies" => { "babel-loader" => "^10.0.0" } })
        )

        expect($stderr).to receive(:puts).with(/Shakapacker defaults to SWC.*Babel was detected/)
        expect(config.javascript_transpiler).to eq("babel")
      end

      it "continues past bare node_modules markers to find package.json declarations" do
        write_config(<<~YAML)
          test:
            source_path: workspace/nested/app/javascript
            source_entry_path: entrypoints
            public_root_path: public
            public_output_path: packs
            assets_bundler: webpack
        YAML
        FileUtils.mkdir_p(app_root.join("workspace/nested/node_modules"))
        File.write(
          app_root.join("workspace/package.json"),
          JSON.generate({ "devDependencies" => { "babel-loader" => "^10.0.0" } })
        )

        expect($stderr).to receive(:puts).with(/Shakapacker defaults to SWC.*Babel was detected/)
        expect(config.javascript_transpiler).to eq("babel")
      end

      it "does not warn about a false transpiler mismatch for the configured JavaScript package root" do
        previous_node_env = ENV["NODE_ENV"]
        ENV["NODE_ENV"] = "development"
        write_config(<<~YAML)
          test:
            source_path: client/app/javascript
            source_entry_path: entrypoints
            public_root_path: public
            public_output_path: packs
            assets_bundler: webpack
        YAML
        FileUtils.mkdir_p(app_root.join("client"))
        File.write(
          app_root.join("client/package.json"),
          JSON.generate({
            "devDependencies" => {
              "babel-loader" => "^10.0.0",
              "@babel/core" => "^7.0.0"
            }
          })
        )
        write_package_json(
          "@swc/core" => "^1.0.0"
        )

        expect($stderr).to receive(:puts).with(/Shakapacker defaults to SWC.*Babel was detected/)
        expect($stderr).not_to receive(:puts).with(/Transpiler Configuration Mismatch Detected/)
        expect(config.javascript_transpiler).to eq("babel")
      ensure
        if previous_node_env.nil?
          ENV.delete("NODE_ENV")
        else
          ENV["NODE_ENV"] = previous_node_env
        end
      end

      it "preserves rspack SWC behavior without swc-loader" do
        write_config(<<~YAML)
          test:
            source_path: app/javascript
            source_entry_path: entrypoints
            public_root_path: public
            public_output_path: packs
            assets_bundler: rspack
        YAML
        write_package_json(
          "babel-loader" => "^10.0.0",
          "@babel/core" => "^7.0.0"
        )

        expect($stderr).not_to receive(:puts).with(/Shakapacker defaults to SWC/)
        expect(config.javascript_transpiler).to eq("swc")
      end
    end
  end

  describe "#assets_bundler" do
    let(:app_root) { Pathname.new(Dir.mktmpdir) }
    let(:config_path) { app_root.join("config/shakapacker.yml") }
    let(:config) do
      Shakapacker::Configuration.new(
        root_path: app_root,
        config_path: config_path,
        env: "test"
      )
    end

    before do
      FileUtils.mkdir_p(config_path.dirname)
    end

    after do
      FileUtils.rm_rf(app_root)
    end

    # assets_bundler gives SHAKAPACKER_ASSETS_BUNDLER precedence over the YAML file,
    # so an ambient value would silently replace what these examples assert.
    around do |example|
      previous = ENV["SHAKAPACKER_ASSETS_BUNDLER"]
      ENV.delete("SHAKAPACKER_ASSETS_BUNDLER")
      example.run
    ensure
      if previous.nil?
        ENV.delete("SHAKAPACKER_ASSETS_BUNDLER")
      else
        ENV["SHAKAPACKER_ASSETS_BUNDLER"] = previous
      end
    end

    def write_config(contents)
      File.write(config_path, contents)
    end

    def capture_stderr
      original = $stderr
      $stderr = StringIO.new
      yield
      $stderr.string
    ensure
      $stderr = original
    end

    # These match package/config.ts, where an empty string is falsy and whitespace is not.
    context "with an empty value" do
      it "falls back to the config file when SHAKAPACKER_ASSETS_BUNDLER is empty" do
        ENV["SHAKAPACKER_ASSETS_BUNDLER"] = ""
        write_config("test:\n  assets_bundler: rspack\n")

        expect(config.assets_bundler).to eq("rspack")
        expect(config.rspack?).to be true
        expect(config.webpack?).to be false
      end

      it "falls back to webpack when the config file has no value either" do
        ENV["SHAKAPACKER_ASSETS_BUNDLER"] = ""
        write_config("test:\n  assets_bundler: \"\"\n")

        expect(config.assets_bundler).to eq("webpack")
        expect(config.webpack?).to be true
      end

      it "does not treat a whitespace-only SHAKAPACKER_ASSETS_BUNDLER as empty" do
        ENV["SHAKAPACKER_ASSETS_BUNDLER"] = "  "
        write_config("test:\n  assets_bundler: rspack\n")

        expect(config.assets_bundler).to eq("  ")
      end
    end

    context "with only the legacy 'bundler' key" do
      before do
        write_config(<<~YAML)
          test:
            source_path: app/javascript
            bundler: rspack
        YAML
      end

      it "ignores the legacy value, warns that it is ignored and names the bundler actually used" do
        resolved = nil
        warning = capture_stderr { resolved = config.assets_bundler }

        expect(resolved).to eq("webpack")
        expect(warning).to include("The 'bundler' configuration option is no longer supported")
        expect(warning).to include("its value (rspack) is IGNORED")
        expect(warning).to include("Shakapacker is using 'webpack'")
        expect(warning).to include("Set 'assets_bundler' in your shakapacker.yml instead")
      end

      it "names the environment override in the warning when one is set" do
        ENV["SHAKAPACKER_ASSETS_BUNDLER"] = "rspack"

        resolved = nil
        warning = capture_stderr { resolved = config.assets_bundler }

        expect(resolved).to eq("rspack")
        expect(warning).to include("Shakapacker is using 'rspack'")
      end

      it "names the default bundler in the warning when the environment override is empty" do
        ENV["SHAKAPACKER_ASSETS_BUNDLER"] = ""

        resolved = nil
        warning = capture_stderr { resolved = config.assets_bundler }

        expect(resolved).to eq("webpack")
        expect(warning).to include("Shakapacker is using 'webpack'")
        expect(warning).not_to include("Shakapacker is using ''")
      end

      it "warns only once per instance across repeated calls to assets_bundler, rspack?, and webpack?" do
        warning = capture_stderr do
          config.assets_bundler
          config.rspack?
          config.webpack?
        end

        expect(warning.scan("DEPRECATION WARNING: The 'bundler'").length).to eq(1)
      end

      it "warns again for a fresh instance" do
        capture_stderr { config.assets_bundler }

        other_config = Shakapacker::Configuration.new(
          root_path: app_root,
          config_path: config_path,
          env: "test"
        )
        warning = capture_stderr { other_config.assets_bundler }

        expect(warning).to include("DEPRECATION WARNING: The 'bundler'")
      end
    end

    context "with only the 'assets_bundler' key" do
      before do
        write_config(<<~YAML)
          test:
            source_path: app/javascript
            assets_bundler: rspack
        YAML
      end

      it "resolves the configured bundler without any deprecation warning" do
        resolved = nil
        warning = capture_stderr { resolved = config.assets_bundler }

        expect(resolved).to eq("rspack")
        expect(warning).to eq("")
      end

      it "does not warn even across repeated calls to assets_bundler, rspack?, and webpack?" do
        warning = capture_stderr do
          config.assets_bundler
          config.rspack?
          config.webpack?
        end

        expect(warning).to eq("")
      end
    end

    context "with an empty legacy 'bundler' value" do
      before do
        write_config(<<~YAML)
          test:
            source_path: app/javascript
            bundler:
        YAML
      end

      it "describes the ignored value as empty rather than printing nothing" do
        resolved = nil
        warning = capture_stderr { resolved = config.assets_bundler }

        expect(resolved).to eq("webpack")
        expect(warning).to include("its value (empty) is IGNORED")
      end
    end

    context "with an empty 'assets_bundler' value and a legacy 'bundler' value" do
      before do
        write_config(<<~YAML)
          test:
            source_path: app/javascript
            bundler: rspack
            assets_bundler:
        YAML
      end

      it "does not fall back to the legacy key, matching what package/config.ts builds" do
        resolved = nil
        warning = capture_stderr { resolved = config.assets_bundler }

        expect(resolved).to eq("webpack")
        expect(warning).to eq("")
      end
    end

    context "with an empty 'assets_bundler' value and no legacy key" do
      before do
        write_config(<<~YAML)
          test:
            source_path: app/javascript
            assets_bundler:
        YAML
      end

      it "falls back to the literal webpack default" do
        resolved = nil
        warning = capture_stderr { resolved = config.assets_bundler }

        expect(resolved).to eq("webpack")
        expect(warning).to eq("")
      end
    end

    context "with both 'bundler' and 'assets_bundler' set" do
      before do
        write_config(<<~YAML)
          test:
            source_path: app/javascript
            bundler: webpack
            assets_bundler: rspack
        YAML
      end

      it "resolves 'assets_bundler' and stays silent about the legacy key" do
        resolved = nil
        warning = capture_stderr { resolved = config.assets_bundler }

        expect(resolved).to eq("rspack")
        expect(warning).to eq("")
      end
    end
  end

  describe "#webpack_loader (deprecated)" do
    context "with both webpack_loader and javascript_transpiler set" do
      let(:config) do
        Shakapacker::Configuration.new(
          root_path: ROOT_PATH,
          config_path: Pathname.new(File.expand_path("./test_app/config/shakapacker.yml", __dir__)),
          env: "production"
        )
      end

      it "returns javascript_transpiler value without deprecation warning" do
        data_mock = { webpack_loader: "swc", javascript_transpiler: "esbuild" }
        allow(config).to receive(:data).and_return(data_mock)
        allow(config).to receive(:javascript_transpiler).and_return("esbuild")

        expect($stderr).not_to receive(:puts)
        expect(config.webpack_loader).to eq "esbuild"
      end
    end

    context "with only webpack_loader set" do
      let(:config) do
        Shakapacker::Configuration.new(
          root_path: ROOT_PATH,
          config_path: Pathname.new(File.expand_path("./test_app/config/shakapacker.yml", __dir__)),
          env: "production"
        )
      end

      it "shows deprecation warning and returns javascript_transpiler value" do
        data_mock = { webpack_loader: "swc" }
        allow(config).to receive(:data).and_return(data_mock)
        allow(config).to receive(:fetch).and_call_original
        allow(config).to receive(:fetch).with(:javascript_transpiler).and_return(nil)
        allow(config).to receive(:fetch).with(:webpack_loader).and_return("swc")
        allow(config).to receive(:fetch).with(:assets_bundler).and_return(nil)

        expect($stderr).to receive(:puts).with(/DEPRECATION WARNING.*webpack_loader.*deprecated.*javascript_transpiler/)
        expect(config.javascript_transpiler).to eq "swc"
      end
    end
  end

  describe "javascript_transpiler: 'none'" do
    context "with javascript_transpiler set to 'none'" do
      let(:config) do
        Shakapacker::Configuration.new(
          root_path: ROOT_PATH,
          config_path: Pathname.new(File.expand_path("./test_app/config/shakapacker.yml", __dir__)),
          env: "production"
        )
      end

      it "accepts 'none' as a valid value" do
        allow(config).to receive(:fetch).with(:javascript_transpiler).and_return("none")
        allow(config).to receive(:fetch).with(:webpack_loader).and_return(nil)
        expect(config.javascript_transpiler).to eq "none"
      end

      it "skips transpiler validation when set to 'none'" do
        allow(config).to receive(:fetch).with(:javascript_transpiler).and_return("none")
        allow(config).to receive(:fetch).with(:webpack_loader).and_return(nil)
        allow(config).to receive(:root_path).and_return(ROOT_PATH)

        # Should not trigger any validation warnings
        expect($stderr).not_to receive(:puts)
        expect(config.javascript_transpiler).to eq "none"
      end
    end
  end

  context "with missing environment in config file" do
    let(:config) do
      Shakapacker::Configuration.new(
        root_path: ROOT_PATH,
        config_path: Pathname.new(File.expand_path("./test_app/config/shakapacker_no_precompile.yml", __dir__)),
        env: "staging"
      )
    end

    it "falls back to production environment without raising error" do
      expect { config.compile? }.not_to raise_error
    end

    it "does not raise NoMethodError for deep_symbolize_keys on missing environment" do
      expect { config.fetch(:source_path) }.not_to raise_error
    end

    it "logs a warning about the fallback to production" do
      # Reset memoized data to trigger load again
      config.instance_variable_set(:@data, nil)
      expect(Shakapacker.logger).to receive(:info).with(
        /Shakapacker environment 'staging' not found.*falling back to 'production'/
      )
      config.compile?
    end

    it "returns configuration from production section" do
      # The shakapacker_no_precompile.yml file has shakapacker_precompile: false (from default, inherited by production)
      expect(config.shakapacker_precompile?).to be false
    end
  end

  describe "#precompile_hook" do
    context "with precompile_hook set in config" do
      it "returns the configured precompile_hook" do
        test_config = Tempfile.new(["shakapacker", ".yml"])
        test_config.write(<<~YAML)
          production:
            source_path: app/javascript
            precompile_hook: 'bin/shakapacker-precompile-hook'
        YAML
        test_config.rewind

        config = Shakapacker::Configuration.new(
          root_path: ROOT_PATH,
          config_path: Pathname.new(test_config.path),
          env: "production"
        )

        expect(config.precompile_hook).to eq "bin/shakapacker-precompile-hook"

        test_config.close
        test_config.unlink
      end

      it "strips whitespace from the hook command" do
        test_config = Tempfile.new(["shakapacker", ".yml"])
        test_config.write(<<~YAML)
          production:
            source_path: app/javascript
            precompile_hook: '  bin/shakapacker-precompile-hook  '
        YAML
        test_config.rewind

        config = Shakapacker::Configuration.new(
          root_path: ROOT_PATH,
          config_path: Pathname.new(test_config.path),
          env: "production"
        )

        expect(config.precompile_hook).to eq "bin/shakapacker-precompile-hook"

        test_config.close
        test_config.unlink
      end
    end

    context "without precompile_hook set in config" do
      it "returns nil" do
        test_config = Tempfile.new(["shakapacker", ".yml"])
        test_config.write(<<~YAML)
          production:
            source_path: app/javascript
        YAML
        test_config.rewind

        config = Shakapacker::Configuration.new(
          root_path: ROOT_PATH,
          config_path: Pathname.new(test_config.path),
          env: "production"
        )

        expect(config.precompile_hook).to be_nil

        test_config.close
        test_config.unlink
      end
    end

    context "with empty string precompile_hook" do
      it "returns nil for empty string" do
        test_config = Tempfile.new(["shakapacker", ".yml"])
        test_config.write(<<~YAML)
          production:
            source_path: app/javascript
            precompile_hook: ''
        YAML
        test_config.rewind

        config = Shakapacker::Configuration.new(
          root_path: ROOT_PATH,
          config_path: Pathname.new(test_config.path),
          env: "production"
        )

        expect(config.precompile_hook).to be_nil

        test_config.close
        test_config.unlink
      end

      it "returns nil for whitespace-only string" do
        test_config = Tempfile.new(["shakapacker", ".yml"])
        test_config.write(<<~YAML)
          production:
            source_path: app/javascript
            precompile_hook: '   '
        YAML
        test_config.rewind

        config = Shakapacker::Configuration.new(
          root_path: ROOT_PATH,
          config_path: Pathname.new(test_config.path),
          env: "production"
        )

        expect(config.precompile_hook).to be_nil

        test_config.close
        test_config.unlink
      end
    end

    context "with invalid precompile_hook type" do
      it "raises error for boolean value" do
        test_config = Tempfile.new(["shakapacker", ".yml"])
        test_config.write(<<~YAML)
          production:
            source_path: app/javascript
            precompile_hook: true
        YAML
        test_config.rewind

        config = Shakapacker::Configuration.new(
          root_path: ROOT_PATH,
          config_path: Pathname.new(test_config.path),
          env: "production"
        )

        expect { config.precompile_hook }.to raise_error(/precompile_hook must be a string/)

        test_config.close
        test_config.unlink
      end

      it "raises error for numeric value" do
        test_config = Tempfile.new(["shakapacker", ".yml"])
        test_config.write(<<~YAML)
          production:
            source_path: app/javascript
            precompile_hook: 123
        YAML
        test_config.rewind

        config = Shakapacker::Configuration.new(
          root_path: ROOT_PATH,
          config_path: Pathname.new(test_config.path),
          env: "production"
        )

        expect { config.precompile_hook }.to raise_error(/precompile_hook must be a string/)

        test_config.close
        test_config.unlink
      end
    end
  end

  describe "#webpack_compile_flags" do
    it "returns configured compile flags" do
      test_config = Tempfile.new(["shakapacker", ".yml"])
      test_config.write(<<~YAML)
        production:
          source_path: app/javascript
          webpack_compile_flags:
            - "--progress"
            - "--fail-on-warnings"
      YAML
      test_config.rewind

      config = Shakapacker::Configuration.new(
        root_path: ROOT_PATH,
        config_path: Pathname.new(test_config.path),
        env: "production"
      )

      expect(config.webpack_compile_flags).to eq ["--progress", "--fail-on-warnings"]

      test_config.close
      test_config.unlink
    end

    it "returns an empty array when compile flags are not configured" do
      test_config = Tempfile.new(["shakapacker", ".yml"])
      test_config.write(<<~YAML)
        production:
          source_path: app/javascript
      YAML
      test_config.rewind

      config = Shakapacker::Configuration.new(
        root_path: ROOT_PATH,
        config_path: Pathname.new(test_config.path),
        env: "production"
      )

      expect(config.webpack_compile_flags).to eq []

      test_config.close
      test_config.unlink
    end

    it "raises error when compile flags are not an array" do
      test_config = Tempfile.new(["shakapacker", ".yml"])
      test_config.write(<<~YAML)
        production:
          source_path: app/javascript
          webpack_compile_flags: "--progress"
      YAML
      test_config.rewind

      config = Shakapacker::Configuration.new(
        root_path: ROOT_PATH,
        config_path: Pathname.new(test_config.path),
        env: "production"
      )

      expect { config.webpack_compile_flags }.to raise_error(/compile flags \(webpack_compile_flags\) must be an array of non-empty strings/)

      test_config.close
      test_config.unlink
    end

    it "raises error when any compile flag is not a string" do
      test_config = Tempfile.new(["shakapacker", ".yml"])
      test_config.write(<<~YAML)
        production:
          source_path: app/javascript
          webpack_compile_flags:
            - "--progress"
            - true
      YAML
      test_config.rewind

      config = Shakapacker::Configuration.new(
        root_path: ROOT_PATH,
        config_path: Pathname.new(test_config.path),
        env: "production"
      )

      expect { config.webpack_compile_flags }.to raise_error(/compile flags \(webpack_compile_flags\) must be an array of non-empty strings/)

      test_config.close
      test_config.unlink
    end

    it "raises error when compile flags include the passthrough separator" do
      test_config = Tempfile.new(["shakapacker", ".yml"])
      test_config.write(<<~YAML)
        production:
          source_path: app/javascript
          webpack_compile_flags:
            - "--"
            - "--progress"
      YAML
      test_config.rewind

      config = Shakapacker::Configuration.new(
        root_path: ROOT_PATH,
        config_path: Pathname.new(test_config.path),
        env: "production"
      )

      expect { config.webpack_compile_flags }.to raise_error(/must not include "--"/)

      test_config.close
      test_config.unlink
    end

    it "raises error when compile flags include an empty string" do
      test_config = Tempfile.new(["shakapacker", ".yml"])
      test_config.write(<<~YAML)
        production:
          source_path: app/javascript
          webpack_compile_flags:
            - "--progress"
            - ""
      YAML
      test_config.rewind

      config = Shakapacker::Configuration.new(
        root_path: ROOT_PATH,
        config_path: Pathname.new(test_config.path),
        env: "production"
      )

      expect { config.webpack_compile_flags }.to raise_error(/non-empty strings/)

      test_config.close
      test_config.unlink
    end

    it "raises error when compile flags include Shakapacker wrapper flags" do
      test_config = Tempfile.new(["shakapacker", ".yml"])
      test_config.write(<<~YAML)
        production:
          source_path: app/javascript
          webpack_compile_flags:
            - "--debug-shakapacker"
      YAML
      test_config.rewind

      config = Shakapacker::Configuration.new(
        root_path: ROOT_PATH,
        config_path: Pathname.new(test_config.path),
        env: "production"
      )

      expect { config.webpack_compile_flags }.to raise_error(/wrapper\/short-circuit\/watch\/managed flags/)

      test_config.close
      test_config.unlink
    end

    it "raises error when compile flags include runner short-circuit flags" do
      ["--help=verbose", "--help=compact", "-h=compact"].each do |help_flag|
        test_config = Tempfile.new(["shakapacker", ".yml"])

        begin
          test_config.write(<<~YAML)
            production:
              source_path: app/javascript
              webpack_compile_flags:
                - #{help_flag.inspect}
          YAML
          test_config.rewind

          config = Shakapacker::Configuration.new(
            root_path: ROOT_PATH,
            config_path: Pathname.new(test_config.path),
            env: "production"
          )

          expect { config.webpack_compile_flags }.to raise_error(/wrapper\/short-circuit\/watch\/managed flags/)
        ensure
          test_config.close
          test_config.unlink
        end
      end
    end

    it "raises error when compile flags include watch-mode flags" do
      ["--watch", "--watch=true", "-w=true"].each do |watch_flag|
        test_config = Tempfile.new(["shakapacker", ".yml"])

        begin
          test_config.write(<<~YAML)
            production:
              source_path: app/javascript
              webpack_compile_flags:
                - #{watch_flag.inspect}
          YAML
          test_config.rewind

          config = Shakapacker::Configuration.new(
            root_path: ROOT_PATH,
            config_path: Pathname.new(test_config.path),
            env: "production"
          )

          expect { config.webpack_compile_flags }.to raise_error(/wrapper\/short-circuit\/watch\/managed flags/)
        ensure
          test_config.close
          test_config.unlink
        end
      end
    end

    it "raises error when compile flags include managed Shakapacker flags" do
      [
        "--config",
        "--config=custom.js",
        "-c=custom.js",
        "--node-env=development",
        "--nodeEnv=development",
        "--bundler",
        "--build=dev",
        "--init",
        "--list-builds"
      ].each do |managed_flag|
        test_config = Tempfile.new(["shakapacker", ".yml"])

        begin
          test_config.write(<<~YAML)
            production:
              source_path: app/javascript
              webpack_compile_flags:
                - #{managed_flag.inspect}
          YAML
          test_config.rewind

          config = Shakapacker::Configuration.new(
            root_path: ROOT_PATH,
            config_path: Pathname.new(test_config.path),
            env: "production"
          )

          expect { config.webpack_compile_flags }.to raise_error(/wrapper\/short-circuit\/watch\/managed flags/)
        ensure
          test_config.close
          test_config.unlink
        end
      end
    end
  end

  context "with completely missing environment and no default section" do
    it "handles missing default section gracefully" do
      # Create a minimal config file with no default or development sections
      test_config = Tempfile.new(["shakapacker", ".yml"])
      test_config.write(<<~YAML)
        production:
          source_path: app/javascript
      YAML
      test_config.rewind

      config = Shakapacker::Configuration.new(
        root_path: ROOT_PATH,
        config_path: Pathname.new(test_config.path),
        env: "staging"
      )

      # Should not raise error, should return empty config
      expect { config.fetch(:source_path) }.not_to raise_error

      test_config.close
      test_config.unlink
    end

    it "logs when falling back to bundled defaults" do
      test_config = Tempfile.new(["shakapacker", ".yml"])
      test_config.write(<<~YAML)
        development:
          source_path: app/javascript
      YAML
      test_config.rewind

      config = Shakapacker::Configuration.new(
        root_path: ROOT_PATH,
        config_path: Pathname.new(test_config.path),
        env: "staging"
      )

      expect(Shakapacker.logger).to receive(:info).with(
        /Shakapacker environment 'staging' not found.*falling back to 'none \(will use bundled defaults\)'/
      )
      config.fetch(:source_path)

      test_config.close
      test_config.unlink
    end
  end
end
