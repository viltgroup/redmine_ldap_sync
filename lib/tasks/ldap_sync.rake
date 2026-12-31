# encoding: utf-8
namespace :redmine do
  namespace :plugins do
    namespace :ldap_sync do

      desc "Synchronize redmine's users fields and groups with those on LDAP"
      task :sync_users => :environment do |t, args|
        ensure_infectors_loaded
        init_task

        AuthSourceLdap.activate_users! unless ENV['ACTIVATE_USERS'].nil?
        AuthSourceLdap.all.each do |as|
          trace "Synchronizing '#{as.name}' users..."
          as.sync_users
        end
      end

      desc "Synchronize redmine's groups fields with those on LDAP"
      task :sync_groups => :environment do |t, args|
        ensure_infectors_loaded
        init_task

        AuthSourceLdap.all.each do |as|
          trace "Synchronizing '#{as.name}' groups..."
          as.sync_groups
        end
      end

      desc "Synchronize both redmine's users and groups with LDAP"
      task :sync_all => :environment do |t, args|
        ensure_infectors_loaded
        init_task

        AuthSourceLdap.activate_users! unless ENV['ACTIVATE_USERS'].nil?
        AuthSourceLdap.all.each do |as|
          trace "Synchronizing '#{as.name}' groups and users..."
          as.sync_all
        end
      end

      def ensure_infectors_loaded
        # to_prepare nem fut rake task-nál, ezért itt töltjük be az infectorokat
        vendor_lib = File.expand_path('../../vendor/ldap_sync_lib', File.dirname(__FILE__))
        $LOAD_PATH.unshift(vendor_lib) unless $LOAD_PATH.include?(vendor_lib)
        require 'core_ext'
        require 'infectors'
      end

      def init_task
        AuthSourceLdap.running_rake!

        if defined?(ActiveRecord::Base)
          ActiveRecord::Base.logger = Logger.new(STDOUT)
          ActiveRecord::Base.logger.level = Logger::WARN
        end

        if %w(summary debug error change silent).include? ENV['LOG_LEVEL']
          AuthSourceLdap.trace_level = ENV['LOG_LEVEL'].to_sym
        end

        unless ENV['DRY_RUN'].nil?
          # Nothing is saved, so there are no changes to summarize
          AuthSourceLdap.trace_level = :debug if AuthSourceLdap.trace_level == :summary
          trace "\n!!! Dry-run execution !!!\n"
          User.send :include, LdapSync::DryRun::User
          Group.send :include, LdapSync::DryRun::Group
        end
      end
    end

    def trace(msg)
      return if [:summary, :silent, :error, :change].include?(AuthSourceLdap.trace_level)
      puts msg
    end

    namespace :redmine_ldap_sync do
      task :sync_users => 'redmine:plugins:ldap_sync:sync_users'
    end
  end
end
