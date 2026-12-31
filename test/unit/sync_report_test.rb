# encoding: utf-8
require File.expand_path('../../test_helper', __FILE__)

class SyncReportTest < ActiveSupport::TestCase

  setup do
    @report = LdapSync::SyncReport.new('LDAP test server')
    @report.checked :group
    @report.checked :user, 20
  end

  test "should be a single line when nothing changed" do
    assert_match(/\A\[LDAP sync\] LDAP test server: checked 1 group, 20 users in [\d.]+s; no changes\z/, @report.to_s)
  end

  test "should have one line for each changed user or group" do
    @report.change :group, 'Säyeldas', 'created'
    @report.change :user, 'loadgeek', 'added to Säyeldas'
    @report.change :user, 'loadgeek', 'updated mail'

    header, *lines = @report.to_s.lines(:chomp => true)
    assert_include 'changed 1 group, 1 user', header
    assert_equal [
      '[LDAP sync]   group Säyeldas: created',
      '[LDAP sync]   user loadgeek: added to Säyeldas; updated mail'
    ], lines
  end

  test "should have one line for each kind of problem" do
    7.times {|i| @report.problem 'could not create user', "user#{i}", 'Email cannot be blank' }

    header, *lines = @report.to_s.lines(:chomp => true)
    assert_include 'no changes; 7 problems', header
    assert_equal [
      '[LDAP sync]   could not create user user0, user1, user2, user3, user4 and 2 more: Email cannot be blank'
    ], lines
  end

  test "should show why the synchronization stopped" do
    @report.failed RuntimeError.new("connection\nreset")

    assert_equal 1, @report.to_s.lines.size
    assert_include 'stopped by an error: connection reset', @report.to_s
  end

  test "should tell a dry run apart on every line" do
    report = LdapSync::SyncReport.new('LDAP test server', :dry_run => true)
    report.change :user, 'loadgeek', 'updated mail'

    assert report.to_s.lines.all? {|line| line.start_with? '[LDAP sync dry run] ' }
    assert_include 'nothing was saved', report.to_s
  end

  test "should accept binary values" do
    @report.problem 'could not create user', "caf\xC9".b, 'Email cannot be blank'

    assert_include 'could not create user caf?: Email cannot be blank', @report.to_s
  end
end
