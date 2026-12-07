import Testing
@testable import RefactorKit

@Test func load_185UsesOne45AndOne25() {
    let result = PlateLoading.load(target: 185, bar: 45, availablePlates: PlateLoading.availablePlates(unit: .pounds))
    #expect(result.platesPerSide == [
        PlateLoading.Plate(weight: 45, countPerSide: 1),
        PlateLoading.Plate(weight: 25, countPerSide: 1),
    ])
    #expect(result.loadedWeight == 185)
    #expect(result.remainder == 0)
}

@Test func load_225UsesTwo45s() {
    let result = PlateLoading.load(target: 225, bar: 45, availablePlates: [45, 25, 10, 5, 2.5])
    #expect(result.platesPerSide == [PlateLoading.Plate(weight: 45, countPerSide: 2)])
    #expect(result.remainder == 0)
}

@Test func load_reportsRemainderWhenTargetIsNotLoadable() {
    let result = PlateLoading.load(target: 132, bar: 45, availablePlates: [45, 35, 25, 10, 5, 2.5])
    #expect(result.loadedWeight == 130)
    #expect(abs(result.remainder - 2) < 0.001)
}

@Test func load_belowBarUsesTheEmptyBar() {
    let result = PlateLoading.load(target: 40, bar: 45, availablePlates: [45, 25])
    #expect(result.platesPerSide.isEmpty)
    #expect(result.loadedWeight == 45)
    #expect(result.remainder == -5)
}

@Test func label_keepsQuarterPlates() {
    #expect(PlateLoading.label(1.25) == "1.25")
    #expect(PlateLoading.label(22.5) == "22.5")
    #expect(PlateLoading.label(45) == "45")
}

@Test func load_100kgUsesHeaviestPlatesFirst() {
    let result = PlateLoading.load(target: 100, bar: 20, availablePlates: PlateLoading.availablePlates(unit: .kilograms))
    #expect(result.platesPerSide == [
        PlateLoading.Plate(weight: 25, countPerSide: 1),
        PlateLoading.Plate(weight: 15, countPerSide: 1),
    ])
    #expect(result.loadedWeight == 100)
    #expect(result.remainder == 0)
}
