require 'spec_helper'
require 'cm_sms/webhook/response'

RSpec.describe CmSms::Webhook::Response do
  # A single `messages.msg` entry, per the documented default format:
  # https://docs.cm.com/messaging/business-messaging/status-reports
  let(:msg) do
    {
      'received' => '2024-01-02T03:04:05',
      'to' => '+8190XXXXXXXX',
      'reference' => 'gid://app/Message/1c',
      'status' => {
        'code' => 2,
        'errorCode' => 'Delivered',
        'errorDescription' => ''
      },
      'operator' => 'NTT Docomo'
    }
  end

  let(:response) { described_class.new(msg) }

  describe '.parse' do
    let(:envelope) { { 'messages' => { 'msg' => msg } } }

    context 'with a single msg object' do
      subject { described_class.parse(envelope) }

      it { is_expected.to be_an(Array).and have_attributes(size: 1) }

      it 'extracts the message fields' do
        report = subject.first
        expect(report).to be_a(described_class)
        expect(report.reference).to eq('gid://app/Message/1c')
        expect(report.status_code).to eq(2)
        expect(report).to be_delivered
      end
    end

    context 'with an array of msg objects' do
      let(:envelope) do
        { 'messages' => { 'msg' => [msg, msg.merge('reference' => 'ref-2', 'status' => { 'code' => 3 })] } }
      end
      subject { described_class.parse(envelope) }

      it { is_expected.to have_attributes(size: 2) }
      it { expect(subject.map(&:reference)).to eq(['gid://app/Message/1c', 'ref-2']) }
      it { expect(subject.map(&:status_code)).to eq([2, 3]) }
    end

    context 'with a raw JSON string body' do
      subject { described_class.parse(JSON.generate(envelope)) }

      it { is_expected.to have_attributes(size: 1) }
      it { expect(subject.first.reference).to eq('gid://app/Message/1c') }
    end

    context 'with symbol keys' do
      subject { described_class.parse(messages: { msg: { reference: 'r', status: { code: 2 } } }) }

      it { expect(subject.first.reference).to eq('r') }
      it { expect(subject.first).to be_delivered }
    end

    context 'with an unparseable or empty body' do
      it { expect(described_class.parse('not json')).to eq([]) }
      it { expect(described_class.parse('')).to eq([]) }
      it { expect(described_class.parse({})).to eq([]) }
      it { expect(described_class.parse({ 'messages' => {} })).to eq([]) }
      it { expect(described_class.parse(nil)).to eq([]) }
    end
  end

  describe '#status_code' do
    it 'returns the integer code' do
      expect(response.status_code).to eq(2)
    end

    context 'when the code is a quoted string (templated "[STATUS]")' do
      let(:msg) { super().merge('status' => { 'code' => '3' }) }
      it { expect(response.status_code).to eq(3) }
    end

    context 'when the status object is absent' do
      let(:msg) { super().tap { |m| m.delete('status') } }
      it { expect(response.status_code).to be_nil }
    end

    context 'when the code is blank or non-numeric' do
      it { expect(described_class.new(msg.merge('status' => { 'code' => '' })).status_code).to be_nil }
      it { expect(described_class.new(msg.merge('status' => { 'code' => 'x' })).status_code).to be_nil }
    end
  end

  describe 'status predicates' do
    def with_code(code)
      described_class.new(msg.merge('status' => { 'code' => code }))
    end

    it { expect(with_code(0)).to be_accepted }
    it { expect(with_code(1)).to be_rejected }
    it { expect(with_code(2)).to be_delivered }
    it { expect(with_code(3)).to be_failed }
    it { expect(with_code(4)).to be_read }

    it 'is mutually exclusive' do
      expect(with_code(2)).to be_delivered
      expect(with_code(2)).not_to be_failed
      expect(with_code(2)).not_to be_rejected
    end

    context 'when the code is missing' do
      let(:msg) { super().tap { |m| m.delete('status') } }
      it { expect(response).not_to be_accepted } # nil code != 0
      it { expect(response).not_to be_delivered }
    end
  end

  describe '#error?' do
    it { expect(described_class.new(msg.merge('status' => { 'code' => 1 }))).to be_error } # rejected
    it { expect(described_class.new(msg.merge('status' => { 'code' => 3 }))).to be_error } # failed
    it { expect(described_class.new(msg.merge('status' => { 'code' => 2 }))).not_to be_error } # delivered
    it { expect(described_class.new(msg.merge('status' => { 'code' => 0 }))).not_to be_error } # accepted
  end

  describe '#terminal?' do
    it { expect(described_class.new(msg.merge('status' => { 'code' => 2 }))).to be_terminal } # delivered
    it { expect(described_class.new(msg.merge('status' => { 'code' => 3 }))).to be_terminal } # failed
    it { expect(described_class.new(msg.merge('status' => { 'code' => 1 }))).to be_terminal } # rejected
    it { expect(described_class.new(msg.merge('status' => { 'code' => 0 }))).not_to be_terminal } # accepted
    it { expect(described_class.new(msg.merge('status' => { 'code' => 4 }))).not_to be_terminal } # read
  end

  describe '#received / #received_at' do
    it { expect(response.received).to eq('2024-01-02T03:04:05') }
    it { expect(response.received_at).to be_a(Time) }
    it { expect(response.received_at).to eq(Time.parse('2024-01-02T03:04:05')) }

    context 'when received is absent' do
      let(:msg) { super().tap { |m| m.delete('received') } }
      it { expect(response.received_at).to be_nil }
    end

    context 'when received is unparseable' do
      let(:msg) { super().merge('received' => 'not-a-time') }
      it { expect(response.received_at).to be_nil }
    end
  end

  describe 'field accessors' do
    it { expect(response.recipient).to eq('+8190XXXXXXXX') }
    it { expect(response.reference).to eq('gid://app/Message/1c') }
    it { expect(response.operator).to eq('NTT Docomo') }
    it { expect(response.error_code).to eq('Delivered') }
    it { expect(response.error_description).to eq('') }
    it { expect(response.attributes).to include('reference' => 'gid://app/Message/1c') }

    context 'when given a non-hash msg' do
      it { expect(described_class.new(nil).status_code).to be_nil }
      it { expect(described_class.new('x').reference).to be_nil }
    end
  end
end
