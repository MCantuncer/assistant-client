import Foundation
import SwiftData

/// Version 1 of the stored data. Add a SchemaV2 and a migration stage for any
/// change to a stored property, so data on the phone survives updates.
public nonisolated enum SchemaV1: VersionedSchema {
    public static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }

    public static var models: [any PersistentModel.Type] {
        [
            Profile.self, Exercise.self, Routine.self, RoutineExercise.self,
            WorkoutSession.self, SetLog.self, PlannedMeal.self, MealLog.self, WaterLog.self,
            Allocation.self, FocusSession.self, Postponement.self, DayClose.self, Goal.self,
        ]
    }
}

public nonisolated enum AppMigrationPlan: SchemaMigrationPlan {
    public static var schemas: [any VersionedSchema.Type] { [SchemaV1.self] }
    public static var stages: [MigrationStage] { [] }
}

public enum AppStore {
    /// The app's container. In memory for previews and tests.
    public static func makeContainer(inMemory: Bool = false) throws -> ModelContainer {
        let schema = Schema(versionedSchema: SchemaV1.self)
        let configuration = ModelConfiguration("DayTracker", schema: schema, isStoredInMemoryOnly: inMemory)
        return try ModelContainer(for: schema, migrationPlan: AppMigrationPlan.self, configurations: [configuration])
    }
}
