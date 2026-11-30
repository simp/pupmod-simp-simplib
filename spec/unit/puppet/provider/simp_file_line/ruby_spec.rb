# frozen_string_literal: true

require 'spec_helper'
require 'tmpdir'

describe Puppet::Type.type(:simp_file_line).provider(:ruby) do
  let(:tmpdir) { Dir.mktmpdir('simp_file_line') }
  let(:path) { File.join(tmpdir, 'target') }
  let(:params) { {} }
  let(:resource) do
    Puppet::Type.type(:simp_file_line).new(
      { name: 'test', path: path, line: 'KEY=new' }.merge(params),
    )
  end
  let(:provider) { described_class.new(resource) }

  before(:each) do
    catalog = Puppet::Resource::Catalog.new
    catalog.add_resource(resource)
  end

  after(:each) { FileUtils.remove_entry(tmpdir) }

  context 'when the file does not exist' do
    it 'reports the line as missing' do
      expect(provider.exists?).to be_falsey
    end

    it 'creates the file with the line' do
      provider.create
      expect(File.read(path)).to eq("KEY=new\n")
    end

    context 'with match' do
      let(:params) { { match: '^KEY=' } }

      it 'reports the line as missing' do
        expect(provider.exists?).to be_falsey
      end

      it 'creates the file with the line' do
        provider.create
        expect(File.read(path)).to eq("KEY=new\n")
      end
    end

    context 'with prepend' do
      let(:params) { { prepend: true } }

      it 'creates the file with the line' do
        provider.create
        expect(File.read(path)).to eq("KEY=new\n")
      end
    end

    context 'with ensure => absent' do
      let(:params) { { ensure: 'absent' } }

      it 'has nothing to remove' do
        expect(provider.exists?).to be_falsey
        expect(File.exist?(path)).to be false
      end
    end
  end

  context 'when the file exists' do
    before(:each) { File.write(path, "first\nKEY=old\nlast\n") }

    it 'appends the line' do
      expect(provider.exists?).to be_falsey
      provider.create
      expect(File.read(path)).to eq("first\nKEY=old\nlast\nKEY=new\n")
    end

    context 'with match' do
      let(:params) { { match: '^KEY=' } }

      it 'replaces the matching line' do
        provider.create
        expect(File.read(path)).to eq("first\nKEY=new\nlast\n")
      end
    end

    context 'when the line is already present' do
      before(:each) { File.write(path, "first\nKEY=new\n") }

      it 'reports the line as present' do
        expect(provider.exists?).to be_truthy
      end
    end
  end
end
