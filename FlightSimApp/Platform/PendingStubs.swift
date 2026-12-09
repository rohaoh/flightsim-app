func makeMetalRenderer() -> Renderer { return Renderer() }
enum AppLifecycle { static func reload() {} }
func makeBridge(_ gx: Double, _ el: Double, _ gz: Double, _ yaw: Double) -> BridgeGroup { return BridgeGroup() }
func makeGarage(_ gx: Double, _ el: Double, _ gz: Double, _ yaw: Double) -> GarageGroup { let g = GarageGroup(); g.u = Mesh(BoxGeometry(1, 1, 1), MeshBasicMaterial()); return g }
