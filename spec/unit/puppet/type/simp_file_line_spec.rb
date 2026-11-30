#!/usr/bin/env rspec

require 'spec_helper'

describe Puppet::Type.type(:simp_file_line) do
  let(:params) { { name: 'foo', path: '/tmp/foo', line: 'bar' } }

  it 'logs a deprecation warning pointing at file_line' do
    expect(Puppet).to receive(:deprecation_warning).with(%r{simp_file_line.*deprecated.*file_line}, 'simplib::simp_file_line')
    described_class.new(params)
  end

  it 'does not log the warning when SIMPLIB_NOLOG_DEPRECATIONS is set' do
    stub_const('ENV', ENV.to_hash.merge('SIMPLIB_NOLOG_DEPRECATIONS' => 'true'))
    expect(Puppet).not_to receive(:deprecation_warning)
    described_class.new(params)
  end

  it 'still requires line and path' do
    allow(Puppet).to receive(:deprecation_warning)
    expect { described_class.new(name: 'foo') }.to raise_error(Puppet::Error, %r{line and path})
  end
end
