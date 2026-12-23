import 'muscle.dart';

/// What the person sees when they compare two photos of one area.
enum Change {
  more('Bigger or clearer'),
  same('About the same'),
  unsure('Hard to tell');

  const Change(this.label);

  final String label;
}

enum ProposalStatus { open, accepted, declined }

/// A change to the plan that waits for a yes or no.
class PlanProposal {
  const PlanProposal({
    required this.dayId,
    required this.exerciseId,
    required this.fromSets,
    required this.toSets,
    required this.group,
    required this.why,
    this.status = ProposalStatus.open,
  });

  factory PlanProposal.fromJson(Map<String, dynamic> json) => PlanProposal(
        dayId: json['day'] as String,
        exerciseId: json['exercise'] as String,
        fromSets: json['from'] as int,
        toSets: json['to'] as int,
        group: MuscleGroup.values.byName(json['group'] as String),
        why: json['why'] as String,
        status: ProposalStatus.values.byName(json['status'] as String),
      );

  final String dayId;
  final String exerciseId;
  final int fromSets;
  final int toSets;
  final MuscleGroup group;
  final String why;
  final ProposalStatus status;

  PlanProposal withStatus(ProposalStatus status) => PlanProposal(
        dayId: dayId,
        exerciseId: exerciseId,
        fromSets: fromSets,
        toSets: toSets,
        group: group,
        why: why,
        status: status,
      );

  Map<String, dynamic> toJson() => {
        'day': dayId,
        'exercise': exerciseId,
        'from': fromSets,
        'to': toSets,
        'group': group.name,
        'why': why,
        'status': status.name,
      };
}

/// A comparison of two photo sets, with what PAL made of it.
class CheckIn {
  const CheckIn({
    required this.id,
    required this.createdAt,
    required this.fromDate,
    required this.toDate,
    required this.changes,
    required this.notes,
    required this.proposals,
    required this.usedAi,
  });

  final int id;
  final DateTime createdAt;
  final DateTime fromDate;
  final DateTime toDate;
  final Map<MuscleGroup, Change> changes;

  /// What PAL concluded for each area that needed a word.
  final List<String> notes;
  final List<PlanProposal> proposals;
  final bool usedAi;
}
