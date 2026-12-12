# frozen_string_literal: true

require 'minitest/mock'

# A user who is not an admin reaches RailsAdmin only through a role's permissions (thecore_auth_commons,
# Permission rows the Dummy app has no tables for): with_ability stands in for such a role by making
# every Ability.new (CanCanCan's and RailsAdmin's) an instance of +ability_class+.
module StubAbility
  def with_ability(ability_class, &)
    Ability.stub(:new, ->(user) { ability_class.new(user) }, &)
  end
end
