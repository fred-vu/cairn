require "test_helper"

# The install's VAPID keys (M10): made on first use in the data folder,
# readable by their owner alone, and the same pair every time after.
class CairnVapidTest < ActiveSupport::TestCase
  test "keys are made once in the data folder and kept private" do
    Dir.mktmpdir do |dir|
      with_env("CAIRN_DATA" => dir) do
        path = File.join(dir, "vapid-test.json")
        assert_not File.exist?(path)
        key = Cairn::Vapid.public_key
        assert File.exist?(path)
        assert_equal "600", format("%o", File.stat(path).mode & 0o777)
        assert_equal 65, Base64.urlsafe_decode64(key).bytesize, "an uncompressed P-256 point"
        assert_equal key, JSON.parse(File.read(path))["public_key"]
        assert_equal [ path ], Dir.glob(File.join(dir, "vapid*")), "no temporary file left behind"
      end
    end
  end

  test "a pair already in the data folder is used, not replaced" do
    Dir.mktmpdir do |dir|
      with_env("CAIRN_DATA" => dir) do
        existing = WebPush.generate_key
        File.write(File.join(dir, "vapid.json"), JSON.generate(public_key: existing.public_key, private_key: existing.private_key))
        assert_equal existing.public_key, Cairn::Vapid.public_key
        assert_equal existing.private_key, Cairn::Vapid.details[:private_key]
      end
    end
  end

  test "each environment prefers its own pair and otherwise uses the old one" do
    Dir.mktmpdir do |dir|
      with_env("CAIRN_DATA" => dir) do
        legacy = File.join(dir, "vapid.json")
        File.write(legacy, JSON.generate(public_key: "old", private_key: "old"))
        File.write(File.join(dir, "vapid-test.json"), JSON.generate(public_key: "test", private_key: "test"))
        assert_equal "test", Cairn::Vapid.public_key
        assert_equal "test", Cairn::Vapid.details[:private_key]
        assert_equal legacy, Cairn::Vapid.path("production")
        assert_equal File.join(dir, "vapid-development.json"), Cairn::Data.vapid_path("development")
      end
    end
  end

  test "a damaged key file is refused with a sentence, and left alone" do
    [ "{not json", "[1,2]", %({"public_key":1}), %({"public_key":"a"}) ].each do |content|
      Dir.mktmpdir do |dir|
        with_env("CAIRN_DATA" => dir) do
          path = File.join(dir, "vapid-test.json")
          File.write(File.join(dir, "vapid.json"), JSON.generate(public_key: "old", private_key: "old"))
          File.write(path, content)
          error = assert_raises(Cairn::Vapid::Unreadable, content) { Cairn::Vapid.public_key }
          assert_equal "#{path} does not hold this install's push keys. Put back the one from your latest backup, " \
            "or delete it and Cairn makes a new pair (each device then turns push on again)", error.message
          assert_equal content, File.read(path), "never replaced behind the owner's back"
        end
      end
    end
  end

  test "the subject is the install's https address, or else its sender" do
    with_env("CAIRN_URL" => "https://cairn.example.org", "CAIRN_SMTP_FROM" => nil) do
      assert_equal "https://cairn.example.org", Cairn::Vapid.subject
    end
    with_env("CAIRN_URL" => nil, "CAIRN_SMTP_FROM" => "team@example.org") do
      assert_equal "mailto:team@example.org", Cairn::Vapid.subject
    end
  end

  test "the keys are not in the repository" do
    tracked = `git -C #{Rails.root} ls-files`.split("\n")
    assert_empty tracked.grep(/vapid(?:-[\w-]+)?\.json\z/)
  end
end
