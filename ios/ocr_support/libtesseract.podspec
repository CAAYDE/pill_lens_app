# tesseract_ocr 0.6.0의 로컬 바이너리 수동 설치 대신 공식 배포본을 사용한다.
Pod::Spec.new do |s|
  s.name = 'libtesseract'
  s.version = '0.2.0'
  s.summary = 'Official libtesseract binary for the OCR comparison engine'
  s.homepage = 'https://github.com/SwiftyTesseract/libtesseract'
  s.license = { :type => 'Apache-2.0' }
  s.author = { 'Steven Sherry' => 'steven.sherry@gmail.com' }
  s.source = { :http => 'https://github.com/SwiftyTesseract/libtesseract/releases/download/0.2.0/libtesseract-0.2.0.xcframework.zip', :sha256 => 'cc42f3424047adc7064e6bb67d5039385629ee42199fcbb0553f57f1110d8c90' }
  s.ios.deployment_target = '11.0'
  s.vendored_frameworks = 'libtesseract.xcframework'
end
