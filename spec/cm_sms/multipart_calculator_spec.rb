require 'spec_helper'
require 'cm_sms/multipart_calculator'

RSpec.describe CmSms::MultipartCalculator do
  describe '#num_parts' do
    let(:emoji) { "\xf0\x9f\x90\x92" }

    it 'gsm auto-detect' do
      [ ['a' * 160, nil, 1],
        ['a' * 161, nil, 2],
        ['a' * 306, nil, 2],
        ['a' * 307, nil, 3],
        ['a' * 459, nil, 3],
        ['a' * 460, nil, 4] ].each do |body, gsm, exp|
        expect(described_class.new(body, gsm).num_parts).to eq exp
      end
    end

    it 'gsm forced' do
      [ ['a' * 160, true, 1],
        ['a' * 161, true, 2],
        ['a' * 306, true, 2],
        ['a' * 307, true, 3],
        ['a' * 459, true, 3],
        ['a' * 460, true, 4],
        ['あ' * 160, true, 1],
        ['あ' * 161, true, 2] ].each do |body, gsm, exp|
        expect(described_class.new(body, gsm).num_parts).to eq exp
      end
    end

    it 'gsm extended chars' do
      [ ['a€' * 53, nil, 1],
        ['a€' * 54, nil, 2],
        ['a€' * 53, false, 2],
        ['a€' * 54, false, 2],
        ['a€' * 53, true, 1],
        ['a€' * 54, true, 2] ].each do |body, gsm, exp|
        expect(described_class.new(body, gsm).num_parts).to eq exp
      end
    end

    it 'ucs2 auto-detect' do
      [ ['あ' * 70, nil, 1],
        ['あ' * 71, nil, 2],
        ['あ' * 134, nil, 2],
        ['あ' * 135, nil, 3],
        ['あ' * 201, nil, 3],
        ['あ' * 202, nil, 4],
        ['a' * 132 + emoji, nil, 2],
        ['a' * 133 + emoji, nil, 3] ].each do |body, gsm, exp|
        expect(described_class.new(body, gsm).num_parts).to eq exp
      end
    end

    it 'ucs2 forced' do
      [ ['あ' * 70, false, 1],
        ['あ' * 71, false, 2],
        ['あ' * 134, false, 2],
        ['あ' * 135, false, 3],
        ['あ' * 201, false, 3],
        ['あ' * 202, false, 4],
        ['a' * 70, false, 1],
        ['a' * 71, false, 2] ].each do |body, gsm, exp|
        expect(described_class.new(body, gsm).num_parts).to eq exp
      end
    end

    it 'calculates length of actual message with emoji' do
      body = <<~MSG.strip
        This is a test. This is a test. This is a test. This is a test.
        This is a test. This is a test. C'est un test. これはテストです。
        🍍🍍🍍🍍🍍🍍🍍🍍🍍
      MSG

      expect(described_class.new(body).num_parts).to eq 3
    end
  end
end
