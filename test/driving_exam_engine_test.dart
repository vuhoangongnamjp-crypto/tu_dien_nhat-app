import 'package:flutter_test/flutter_test.dart';
import 'package:tu_dien_nhat/features/driving_license/domain/driving_exam_engine.dart';
void main() {
  const engine = DrivingExamEngine();
  final questions = [
    const DrivingExamQuestion(id:'a',category:'honmen',status:'active',correctAnswer:true),
    const DrivingExamQuestion(id:'b',category:'honmen',status:'active',correctAnswer:false),
    const DrivingExamQuestion(id:'c',category:'honmen',status:'retired',correctAnswer:true),
  ];
  test('only active and currently effective questions are eligible', () {
    expect(engine.eligibleQuestions(questions,category:'honmen').map((q)=>q.id),['a','b']);
  });
  test('scores true false answers and applies 90 percent threshold', () {
    final result=engine.score(questions.take(2),{'a':true,'b':false});
    expect(result.correctCount,2); expect(result.scorePercent,100); expect(result.passed,isTrue);
    expect(engine.score(questions.take(2),{'a':true,'b':true}).passed,isFalse);
  });
  test('rejects unknown response ids and duplicate exam questions', () {
    expect(()=>engine.score(questions.take(2),{'z':true}),throwsArgumentError);
    expect(()=>engine.score([questions.first,questions.first],{}),throwsArgumentError);
  });
}
