package CrmSyncBudget;
# API budget arithmetic from the comparison page "HubSpot vs Pipedrive".
# The page reads "Verified 25 Oct 2026"; these numbers were written from a read of the page on 28 Nov 2026.
# Vendors change limits. Check their own developer docs before you plan a sync.
# Source page: https://www.onegtmlab.dev/tool-directory/compare/hubspot-vs-pipedrive
use strict;
use warnings;
use POSIX qw(ceil floor);
use Exporter 'import';
our @EXPORT_OK = qw(pipedrive_plan hubspot_plan %PIPEDRIVE_MULTIPLIER %PIPEDRIVE_BURST %HUBSPOT_PER_10S %HUBSPOT_PER_DAY);
our $VERSION = '0.1.0';

our $PAGE_URL  = 'https://www.onegtmlab.dev/tool-directory/compare/hubspot-vs-pipedrive';
our $READ_NOTE = 'page verified 25 Oct 2026, read 28 Nov 2026';

# Pipedrive: daily token budget = 30,000 x plan multiplier x seats, shared by all users and integrations.
our %PIPEDRIVE_MULTIPLIER = (lite => 1, growth => 2, premium => 5, ultimate => 7);
# Burst per token: requests per 2 seconds (Lite 20, Growth 40, Premium 100, Ultimate 120).
our %PIPEDRIVE_BURST = (lite => 20, growth => 40, premium => 100, ultimate => 120);
our $PIPEDRIVE_BASE_TOKENS = 30000;
our $PIPEDRIVE_WRITE_TOKENS  = 5;   # one add or update on v2
our $PIPEDRIVE_SEARCH_TOKENS = 20;  # one v2 search
our $PIPEDRIVE_SEARCH_PER_2S = 10;  # search: 10 requests per 2 seconds on every plan

# HubSpot, privately distributed apps: requests per app per 10 seconds, and per account per day.
our %HUBSPOT_PER_10S = (free => 100, starter => 100, professional => 190, enterprise => 190);
# Professional is left out on purpose: the page says HubSpot's developer docs and product catalog give different figures.
our %HUBSPOT_PER_DAY = (free => 250_000, starter => 250_000, enterprise => 1_000_000);
our $HUBSPOT_BATCH_SIZE    = 100;   # batch create, update and upsert: 100 records per call
our $HUBSPOT_SEARCH_PER_S  = 5;     # search: 5 requests per second per account
our $HUBSPOT_SEARCH_PAGE   = 200;   # up to 200 results per page

sub _whole {
    my ($name, $v) = @_;
    die "$name must be a whole number of 1 or more\n" unless defined $v && $v =~ /^\d+$/ && $v >= 1;
    return $v + 0;
}

# pipedrive_plan(records => N, seats => S, plan => 'lite', search_first => 1)
# Pipedrive has no unique key on domain or email and no batch create or upsert: search first, then create, one record per call.
sub pipedrive_plan {
    my %a = @_;
    my $records = _whole('records', $a{records});
    my $seats   = _whole('seats', $a{seats} // 1);
    my $plan    = lc($a{plan} // 'lite');
    die "unknown Pipedrive plan '$plan' (lite, growth, premium, ultimate)\n" unless exists $PIPEDRIVE_MULTIPLIER{$plan};
    my $search = exists $a{search_first} ? ($a{search_first} ? 1 : 0) : 1;

    my $daily       = $PIPEDRIVE_BASE_TOKENS * $PIPEDRIVE_MULTIPLIER{$plan} * $seats;
    my $per_record  = $PIPEDRIVE_WRITE_TOKENS + ($search ? $PIPEDRIVE_SEARCH_TOKENS : 0);
    my $per_day     = floor($daily / $per_record);
    my $days        = ceil($records / $per_day);
    my $calls       = $records * ($search ? 2 : 1);
    my $burst       = $PIPEDRIVE_BURST{$plan};
    my $write_secs  = ceil($records / $burst) * 2;
    my $search_secs = $search ? ceil($records / $PIPEDRIVE_SEARCH_PER_2S) * 2 : 0;
    return {
        vendor          => 'Pipedrive',
        plan            => $plan,
        daily_tokens    => $daily,
        tokens_per_record => $per_record,
        records_per_day => $per_day,
        days            => $days,
        total_tokens    => $records * $per_record,
        calls           => $calls,
        min_seconds     => $write_secs > $search_secs ? $write_secs : $search_secs,
    };
}

# hubspot_plan(records => N, plan => 'starter', companies => 0)
# Batch upsert takes 100 records per call. Contacts dedupe on email; companies created through the API are not
# deduplicated by domain, so with companies => 1 the plan adds one search per record (5 a second, shared by the account).
# ASSUMPTION: the page does not say how a batch call counts toward the daily limit; this counts one call as one request.
sub hubspot_plan {
    my %a = @_;
    my $records = _whole('records', $a{records});
    my $plan    = lc($a{plan} // 'starter');
    die "unknown HubSpot plan '$plan' (free, starter, professional, enterprise)\n" unless exists $HUBSPOT_PER_10S{$plan};
    my $companies = $a{companies} ? 1 : 0;

    my $batches  = ceil($records / $HUBSPOT_BATCH_SIZE);
    my $searches = $companies ? $records : 0;
    my $calls    = $batches + $searches;
    my $day_cap  = $HUBSPOT_PER_DAY{$plan};              # undef for professional: the page gives no single figure
    my $days     = defined $day_cap ? ceil($calls / $day_cap) : undef;
    my $write_secs  = ceil($batches / $HUBSPOT_PER_10S{$plan}) * 10;
    my $search_secs = ceil($searches / $HUBSPOT_SEARCH_PER_S);
    return {
        vendor       => 'HubSpot',
        plan         => $plan,
        batch_calls  => $batches,
        search_calls => $searches,
        calls        => $calls,
        daily_limit  => $day_cap,
        days         => $days,
        min_seconds  => $write_secs > $search_secs ? $write_secs : $search_secs,
    };
}

1;
