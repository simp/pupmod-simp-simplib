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
  let(:provider) { resource.provider }
  let(:catalog) { Puppet::Resource::Catalog.new }

  # Sync the ensure property the way an agent run does, so that `create` and
  # `destroy` are only called when `exists?` says they are needed.
  def apply
    property = resource.property(:ensure)
    property.sync unless property.safe_insync?(property.retrieve)
  end

  before(:each) do
    catalog.add_resource(resource)
  end

  after(:each) { FileUtils.remove_entry(tmpdir) }

  context 'when the file does not exist' do
    it 'reports the line as missing' do
      expect(provider.exists?).to be_falsey
    end

    it 'creates the file with the line' do
      apply
      expect(File.read(path)).to eq("KEY=new\n")
    end

    context 'with match' do
      let(:params) { { match: '^KEY=' } }

      it 'creates the file with the line' do
        apply
        expect(File.read(path)).to eq("KEY=new\n")
      end
    end

    context 'with prepend' do
      let(:params) { { prepend: true } }

      it 'creates the file with the line' do
        apply
        expect(File.read(path)).to eq("KEY=new\n")
      end
    end

    context 'with ensure => absent' do
      let(:params) { { ensure: 'absent' } }

      it 'does not create the file' do
        expect(provider).not_to receive(:destroy)
        apply
        expect(File.exist?(path)).to be false
      end
    end
  end

  context 'when the directory does not exist' do
    let(:path) { File.join(tmpdir, 'missing', 'target') }

    it 'fails and names the directory' do
      expect { provider.exists? }.to raise_error(Puppet::Error, %r{the directory '#{File.dirname(path)}' does not exist})
    end

    context 'in noop mode' do
      let(:params) { { noop: true } }

      it 'reports the line as missing' do
        expect(provider.exists?).to be_falsey
      end
    end

    context 'with ensure => absent' do
      let(:params) { { ensure: 'absent' } }

      it 'has nothing to remove' do
        expect(provider).not_to receive(:destroy)
        apply
        expect(File.exist?(File.dirname(path))).to be false
      end
    end
  end

  context 'when the file exists' do
    before(:each) { File.write(path, "first\nKEY=old\nlast\n") }

    it 'appends the line' do
      apply
      expect(File.read(path)).to eq("first\nKEY=old\nlast\nKEY=new\n")
    end

    context 'without a trailing newline' do
      before(:each) { File.write(path, "first\nlast") }

      it 'appends the line on a line of its own' do
        apply
        expect(File.read(path)).to eq("first\nlast\nKEY=new\n")
      end
    end

    context 'with prepend' do
      let(:params) { { prepend: true } }

      it 'adds the line at the top' do
        apply
        expect(File.read(path)).to eq("KEY=new\nfirst\nKEY=old\nlast\n")
      end
    end

    context 'with match' do
      let(:params) { { match: '^KEY=' } }

      it 'replaces the matching line' do
        apply
        expect(File.read(path)).to eq("first\nKEY=new\nlast\n")
      end

      context 'when more than one line matches' do
        before(:each) { File.write(path, "KEY=old\nKEY=older\n") }

        it 'fails' do
          expect { provider.create }.to raise_error(Puppet::Error, %r{More than one line in file '#{path}' matches})
        end
      end
    end

    context 'when the line is already present' do
      before(:each) { File.write(path, "first\nKEY=new\n") }

      it 'leaves the file alone' do
        expect(provider).not_to receive(:create)
        apply
        expect(File.read(path)).to eq("first\nKEY=new\n")
      end

      context 'with ensure => absent' do
        let(:params) { { ensure: 'absent' } }

        it 'removes the line' do
          apply
          expect(File.read(path)).to eq("first\n")
        end
      end

      context 'with ensure => absent and a line that ends with a newline' do
        let(:resource) do
          Puppet::Type.type(:simp_file_line).new(
            name: 'test', path: path, line: "KEY=new\n", ensure: 'absent',
          )
        end

        it 'removes the line' do
          apply
          expect(File.read(path)).to eq("first\n")
        end
      end
    end

    context 'when a file resource manages the content' do
      let(:file_resource) do
        Puppet::Type.type(:file).new(path: path, content: "first\nKEY=old\nlast\n")
      end

      before(:each) { catalog.add_resource(file_resource) }

      it 'fails without deconflict' do
        expect { provider.exists? }.to raise_error(Puppet::Error, %r{conflicts with File\[#{path}\]})
      end

      context 'with deconflict' do
        let(:params) { { deconflict: true } }

        it 'leaves the file alone' do
          expect(provider).not_to receive(:create)
          apply
          expect(File.read(path)).to eq("first\nKEY=old\nlast\n")
        end
      end

      context 'with deconflict and ensure => absent' do
        let(:params) { { deconflict: true, ensure: 'absent' } }
        let(:file_resource) do
          Puppet::Type.type(:file).new(path: path, content: "first\nKEY=new\n")
        end

        before(:each) { File.write(path, "first\nKEY=new\n") }

        it 'leaves the file alone' do
          expect(provider).not_to receive(:destroy)
          apply
          expect(File.read(path)).to eq("first\nKEY=new\n")
        end
      end
    end
  end
end
