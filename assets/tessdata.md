# Tesseract 학습 데이터

처방전 OCR 시험(`lib/dev/ocr_lab`)에서 쓰는 Tesseract 모델.

- 출처: https://github.com/tesseract-ocr/tessdata_fast (커밋 `8741641`, 2026-11-25에 받음)
- 라이선스: Apache License 2.0
- `kor.traineddata` 1.7MB, `eng.traineddata` 4.1MB (fast 모델)
- 목록은 `assets/tessdata_config.json`에도 적어야 플러그인이 기기로 복사한다

best 모델과 비교할 때는 tessdata_best의 파일을 같은 이름으로 바꿔 끼운다(언어 이름이 파일 이름이라서).
이 설명 파일은 pubspec에 적지 않아 앱에 들어가지 않는다.
