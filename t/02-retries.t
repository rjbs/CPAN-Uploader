use v5.12.0;
use warnings;

use Test::More tests => 4;

use CPAN::Uploader;

{
  package Logging::Uploader;
  our @ISA = ('CPAN::Uploader');
  sub log { my ($self, $message) = @_; push @{ $self->{logged} }, $message }
}

# Uploads this test file to $uri, allowing two retries, and returns the
# error and how many times it was POSTed
sub try_upload {
  my ($uri) = @_;

  my @logged;
  eval {
    Logging::Uploader->upload_file($0, {
      user       => 'TESTUSER',
      password   => 'secret',
      upload_uri => $uri,
      retries    => 2,
      logged     => \@logged,
    });
  };

  return ($@, scalar grep { /^POSTing upload/ } @logged);
}

{
  # LWP refuses to POST to a file: URL with a 400
  my ($error, $tries) = try_upload('file:///nowhere');

  is($tries, 1, "a 4xx error isn't retried");
  like($error, qr{\Arequest failed with error code 400\n}, "...and dies with that error");
}

{
  # LWP reports a refused connection as a 500
  my ($error, $tries) = try_upload('http://127.0.0.1:9/');

  is($tries, 3, "a 5xx error is retried");
  like($error, qr{\AFailed to upload and reached maximum retry count!\nrequest failed with error code 500\n}, "...and dies with the last error");
}
