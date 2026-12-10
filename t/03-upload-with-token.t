use v5.12.0;
use warnings;

use Test::More tests => 4;

use HTTP::Response;
use LWP::Protocol;

use CPAN::Uploader;

{
  package Logging::Uploader;
  our @ISA = ('CPAN::Uploader');
  sub log { my ($self, $message) = @_; push @{ $self->{logged} }, $message }
}

# Answers http requests in place of PAUSE, and keeps the last one
my $request;

{
  package Fake::PAUSE;
  our @ISA = ('LWP::Protocol');

  sub request {
    my ($self, $this_request) = @_;
    $request = $this_request;

    my $response = HTTP::Response->new(
      200, 'OK', [ 'Content-Type' => 'application/json' ], '{"result":"Upload succeeded"}',
    );
    $response->request($request);

    return $response;
  }
}

LWP::Protocol::implementor(http => 'Fake::PAUSE');

my @logged;

Logging::Uploader->upload_file($0, {
  token      => 'TESTUSER:token-id-1:secret-1',
  upload_uri => 'http://pause.test/api/upload',
  logged     => \@logged,
});

my @fields = $request->content =~ /^Content-Disposition: form-data; name="([^"]+)"/mg;

is($request->uri, 'http://pause.test/api/upload', 'a token upload is POSTed to the API');
is($request->header('Authorization'), 'Bearer TESTUSER:token-id-1:secret-1', '...with the token');
is_deeply(\@fields, [ 'file' ], '...and the file as its only field');
is($logged[-1], 'PAUSE accepted upload: Upload succeeded', "...and logs PAUSE's answer");
