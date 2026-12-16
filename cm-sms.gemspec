lib = File.expand_path('lib', __dir__)
$LOAD_PATH.unshift(lib) unless $LOAD_PATH.include?(lib)
require 'cm_sms/version'

Gem::Specification.new do |spec|
  spec.name          = 'cm-sms'
  spec.version       = CmSms::VERSION
  spec.authors       = ['itschn']
  spec.email         = ['michael.rueffer@hitfoxgroup.com']

  spec.summary       = 'Wrapper for the CM SMS Gateway API.'
  spec.description   = 'Send text messages by means of the HTTP protocol with the service of https://www.cmtelecom.com.'
  spec.homepage      = 'https://github.com/HitFox/cm-sms'
  spec.license       = 'MIT'

  spec.files         = `git ls-files -z`.split("\x0").reject { |f| f.match(%r{^(test|spec|features)/}) }
  spec.bindir        = 'exe'
  spec.executables   = spec.files.grep(%r{^exe/}) { |f| File.basename(f) }
  spec.require_paths = ['lib']
  spec.required_ruby_version = '>= 3.0'

  spec.add_dependency 'gsm_encoder', '>= 0.1.6'

  spec.add_development_dependency 'base64'
  spec.add_development_dependency 'bundler'
  spec.add_development_dependency 'phonelib', '~> 0.6'
  spec.add_development_dependency 'phony', '~> 2.12'
  spec.add_development_dependency 'rake'
  spec.add_development_dependency 'rspec', '~> 3.0'
  spec.add_development_dependency 'rubocop', '~> 1.0'
  spec.add_development_dependency 'webmock', '~> 3.0'
end
