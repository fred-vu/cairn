require "json"
require "fileutils"

# This install's VAPID key pair, which signs every push message (M10). Made
# on first use and kept in the data folder as vapid-ENV.json (readable by its
# owner alone), never in the repository. Every process reads the same file;
# two processes starting at once agree on one pair, since the file is put in
# place with a hard link, which fails if it is already there.
module Cairn
  module Vapid
    FILE = "vapid.json"

    # The file is there but holds no key pair: damaged, or not Cairn's.
    class Unreadable < StandardError; end

    def self.public_key
      keys.fetch("public_key")
    end

    # What WebPush::Request takes as vapid:.
    def self.details
      pair = keys
      { subject: subject, public_key: pair.fetch("public_key"), private_key: pair.fetch("private_key") }
    end

    # Who runs this install, as push services ask: its https address, or the
    # email address it sends from.
    def self.subject
      url = Cairn::Smtp.app_url
      url.start_with?("https://") ? url : "mailto:#{Cairn::Smtp.from}"
    end

    def self.path(env = Rails.env)
      current = Data.vapid_path(env)
      return current if File.exist?(current) || File.exist?(Data.no_legacy_vapid_path(env))

      legacy = Data.path(FILE)
      File.exist?(legacy) ? legacy : current
    end

    def self.keys
      # A restore can replace or remove the file while this process is running.
      file = path
      read(file) || create(file)
    end

    def self.read(file)
      return unless File.exist?(file)

      keys = JSON.parse(File.read(file))
      return keys if keys.is_a?(Hash) && %w[ public_key private_key ].all? { |key| keys[key].is_a?(String) && keys[key].present? }

      raise Unreadable, unreadable(file)
    rescue JSON::ParserError, SystemCallError
      raise Unreadable, unreadable(file)
    end

    def self.unreadable(file)
      "#{file} does not hold this install's push keys. Put back the one from your latest backup, " \
        "or delete it and Cairn makes a new pair (each device then turns push on again)"
    end

    def self.create(file)
      key = WebPush.generate_key
      FileUtils.mkdir_p(File.dirname(file))
      temp = "#{file}.#{Process.pid}.#{SecureRandom.hex(4)}"
      File.write(temp, JSON.generate(public_key: key.public_key, private_key: key.private_key), perm: 0o600)
      begin
        File.link(temp, file)
      rescue Errno::EEXIST
        # Another process made it first; use theirs.
      ensure
        File.delete(temp)
      end
      read(file)
    end
    private_class_method :read, :create, :unreadable
  end
end
