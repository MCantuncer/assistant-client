import Foundation
import SwiftData

/// Version 1 of the stored data, frozen in ModelsV1.swift. For any change to a
/// stored property, add a new version and a migration stage, so data on the
/// phone survives updates.
public nonisolated enum SchemaV1: VersionedSchema {
    public static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }

    public static var models: [any PersistentModel.Type] {
        [
            SchemaV1.Profile.self, SchemaV1.Exercise.self, SchemaV1.Routine.self, SchemaV1.RoutineExercise.self,
            SchemaV1.WorkoutSession.self, SchemaV1.SetLog.self, SchemaV1.PlannedMeal.self, SchemaV1.MealLog.self, SchemaV1.WaterLog.self,
            SchemaV1.Allocation.self, SchemaV1.FocusSession.self, SchemaV1.Postponement.self, SchemaV1.DayClose.self, SchemaV1.Goal.self,
        ]
    }
}

/// Version 2: a profile keeps several goals, pieces of equipment and training times. Frozen in ModelsV2.swift.
public nonisolated enum SchemaV2: VersionedSchema {
    public static var versionIdentifier: Schema.Version { Schema.Version(2, 0, 0) }

    public static var models: [any PersistentModel.Type] {
        [
            SchemaV2.Profile.self, SchemaV2.Exercise.self, SchemaV2.Routine.self, SchemaV2.RoutineExercise.self,
            SchemaV2.WorkoutSession.self, SchemaV2.SetLog.self, SchemaV2.PlannedMeal.self, SchemaV2.MealLog.self, SchemaV2.WaterLog.self,
            SchemaV2.Allocation.self, SchemaV2.FocusSession.self, SchemaV2.Postponement.self, SchemaV2.DayClose.self, SchemaV2.Goal.self,
        ]
    }
}

/// Version 3: a profile keeps the body numbers, pace, eating pattern and work days. Frozen in ModelsV3.swift.
public nonisolated enum SchemaV3: VersionedSchema {
    public static var versionIdentifier: Schema.Version { Schema.Version(3, 0, 0) }

    public static var models: [any PersistentModel.Type] {
        [
            SchemaV3.Profile.self, SchemaV3.Exercise.self, SchemaV3.Routine.self, SchemaV3.RoutineExercise.self,
            SchemaV3.WorkoutSession.self, SchemaV3.SetLog.self, SchemaV3.PlannedMeal.self, SchemaV3.MealLog.self, SchemaV3.WaterLog.self,
            SchemaV3.Allocation.self, SchemaV3.FocusSession.self, SchemaV3.Postponement.self, SchemaV3.DayClose.self, SchemaV3.Goal.self,
        ]
    }
}

/// Version 4: joints to go easy on, and which exercises are the heavy lifts. Frozen in ModelsV4.swift.
public nonisolated enum SchemaV4: VersionedSchema {
    public static var versionIdentifier: Schema.Version { Schema.Version(4, 0, 0) }

    public static var models: [any PersistentModel.Type] {
        [
            SchemaV4.Profile.self, SchemaV4.Exercise.self, SchemaV4.Routine.self, SchemaV4.RoutineExercise.self,
            SchemaV4.WorkoutSession.self, SchemaV4.SetLog.self, SchemaV4.PlannedMeal.self, SchemaV4.MealLog.self, SchemaV4.WaterLog.self,
            SchemaV4.Allocation.self, SchemaV4.FocusSession.self, SchemaV4.Postponement.self, SchemaV4.DayClose.self, SchemaV4.Goal.self,
        ]
    }
}

/// Version 5: stalls, lighter weeks, set growth and swapped exercises. Frozen in ModelsV5.swift.
public nonisolated enum SchemaV5: VersionedSchema {
    public static var versionIdentifier: Schema.Version { Schema.Version(5, 0, 0) }

    public static var models: [any PersistentModel.Type] {
        [
            SchemaV5.Profile.self, SchemaV5.Exercise.self, SchemaV5.Routine.self, SchemaV5.RoutineExercise.self,
            SchemaV5.WorkoutSession.self, SchemaV5.SetLog.self, SchemaV5.PlannedMeal.self, SchemaV5.MealLog.self, SchemaV5.WaterLog.self,
            SchemaV5.Allocation.self, SchemaV5.FocusSession.self, SchemaV5.Postponement.self, SchemaV5.DayClose.self, SchemaV5.Goal.self,
        ]
    }
}

/// Version 6: weigh-ins and what the two-week check changed.
public nonisolated enum SchemaV6: VersionedSchema {
    public static var versionIdentifier: Schema.Version { Schema.Version(6, 0, 0) }

    public static var models: [any PersistentModel.Type] {
        [
            Profile.self, Exercise.self, Routine.self, RoutineExercise.self,
            WorkoutSession.self, SetLog.self, PlannedMeal.self, MealLog.self, WaterLog.self,
            Allocation.self, FocusSession.self, Postponement.self, DayClose.self, Goal.self,
            WeighIn.self,
        ]
    }
}

public nonisolated enum AppMigrationPlan: SchemaMigrationPlan {
    public static var schemas: [any VersionedSchema.Type] { [SchemaV1.self, SchemaV2.self, SchemaV3.self, SchemaV4.self, SchemaV5.self, SchemaV6.self] }
    /// Every step only adds properties with defaults, or a new model.
    public static var stages: [MigrationStage] {
        [
            .lightweight(fromVersion: SchemaV1.self, toVersion: SchemaV2.self),
            .lightweight(fromVersion: SchemaV2.self, toVersion: SchemaV3.self),
            .lightweight(fromVersion: SchemaV3.self, toVersion: SchemaV4.self),
            .lightweight(fromVersion: SchemaV4.self, toVersion: SchemaV5.self),
            .lightweight(fromVersion: SchemaV5.self, toVersion: SchemaV6.self),
        ]
    }
}

public enum AppStore {
    /// The app's container. In memory for previews and tests.
    public static func makeContainer(inMemory: Bool = false) throws -> ModelContainer {
        let schema = Schema(versionedSchema: SchemaV6.self)
        let configuration = ModelConfiguration("DayTracker", schema: schema, isStoredInMemoryOnly: inMemory)
        return try ModelContainer(for: schema, migrationPlan: AppMigrationPlan.self, configurations: [configuration])
    }
}
