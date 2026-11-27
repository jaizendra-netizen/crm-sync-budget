use strict;
use warnings;
use Test::More;
use FindBin qw($Bin);
use lib "$Bin/../lib";
use CrmSyncBudget qw(pipedrive_plan hubspot_plan);

# Pipedrive: 30,000 tokens x multiplier x seats; a v2 add is 5 tokens, a v2 search is 20.
my $p = pipedrive_plan(records => 10000, seats => 1, plan => 'lite');
is $p->{daily_tokens}, 30000, 'Lite, one seat: 30,000 tokens a day';
is $p->{tokens_per_record}, 25, 'search first + add = 25 tokens';
is $p->{records_per_day}, 1200, '30,000 / 25 = 1,200 records a day';
is $p->{days}, 9, '10,000 records take 9 days on one Lite seat';
is $p->{calls}, 20000, 'two calls per record';

$p = pipedrive_plan(records => 10000, seats => 3, plan => 'growth');
is $p->{daily_tokens}, 180000, 'Growth multiplier 2, three seats: 180,000 tokens';
is $p->{days}, 2, '7,200 records a day, so 2 days';

$p = pipedrive_plan(records => 6000, seats => 1, plan => 'lite', search_first => 0);
is $p->{tokens_per_record}, 5, 'write only is 5 tokens';
is $p->{days}, 1, '6,000 writes fit in one 30,000-token day';

is pipedrive_plan(records => 1, plan => 'ultimate', seats => 2)->{daily_tokens}, 420000, 'Ultimate multiplier 7';
is pipedrive_plan(records => 1, plan => 'premium', seats => 1)->{daily_tokens}, 150000, 'Premium multiplier 5';

# burst: Lite 20 requests per 2 seconds, search 10 per 2 seconds
$p = pipedrive_plan(records => 100, plan => 'lite');
is $p->{min_seconds}, 20, '100 searches at 10 per 2 s = 20 s';

# HubSpot: batch of 100, daily caps, 100 per 10 s on Starter
my $h = hubspot_plan(records => 10000, plan => 'starter');
is $h->{batch_calls}, 100, '10,000 records = 100 batch calls';
is $h->{days}, 1, 'one day';
is $h->{daily_limit}, 250000, 'Starter 250,000 a day';
is $h->{min_seconds}, 10, '100 calls fit in one 10-second window on Starter';

$h = hubspot_plan(records => 25050, plan => 'starter');
is $h->{batch_calls}, 251, 'rounds up to 251 batch calls';
is $h->{min_seconds}, 30, '251 calls need 3 windows of 10 s';

$h = hubspot_plan(records => 3000, plan => 'professional');
is $h->{daily_limit}, undef, 'Professional has no single daily figure on the page';
is $h->{days}, undef, 'so no day count is invented';

# companies are not deduplicated by domain: one search per record, 5 a second
$h = hubspot_plan(records => 1000, plan => 'starter', companies => 1);
is $h->{search_calls}, 1000, 'one search per company';
is $h->{min_seconds}, 200, '1,000 searches at 5 a second = 200 s';

# input checks
ok !eval { pipedrive_plan(records => 0); 1 }, 'zero records rejected';
ok !eval { pipedrive_plan(records => 5, plan => 'nope'); 1 }, 'unknown plan rejected';
ok !eval { hubspot_plan(records => 'abc'); 1 }, 'non-number rejected';

done_testing;
