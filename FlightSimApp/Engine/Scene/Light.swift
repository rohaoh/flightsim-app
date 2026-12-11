// three.js Light 계열 대응
import Foundation

class Light: Object3D {
    override var type: String { return "Light" }
    var color: Color
    var intensity: Double
    init(_ color: Int = 0xffffff, _ intensity: Double = 1) { self.color = Color(color); self.intensity = intensity; super.init() }
    init(color: Color, _ intensity: Double = 1) { self.color = color.clone(); self.intensity = intensity; super.init() }
    var shadow: LightShadow?
}

final class LightShadow {
    var camera: Camera
    var bias = 0.0, normalBias = 0.0, radius = 1.0, blurSamples = 8
    var mapSize = Vector2(512, 512)
    var autoUpdate = true, needsUpdate = false
    var map: RenderTarget?
    var matrix = Matrix4()
    var intensity = 1.0
    let frustum = Frustum()
    init(_ c: Camera) { camera = c }
    /// three.js LightShadow.updateMatrices (방향광/스포트광). shadowMatrix 의 y 는 Metal 텍스처 행 방향(위가 0)에 맞춰 뒤집는다.
    func updateMatrices(_ light: Light, _ target: Object3D?) {
        let lp = Vector3().setFromMatrixPosition(light.matrixWorld)
        camera.position.copy(lp)
        if let t = target { camera.lookAt(Vector3().setFromMatrixPosition(t.matrixWorld)) }
        camera.updateMatrixWorld()
        let proj = Matrix4().multiplyMatrices(camera.projectionMatrix, camera.matrixWorldInverse)
        frustum.setFromProjectionMatrix(proj)
        matrix.set(0.5, 0, 0, 0.5,
                   0, -0.5, 0, 0.5,
                   0, 0, 0.5, 0.5,
                   0, 0, 0, 1)
        matrix.multiply(proj)
    }
}

final class AmbientLight: Light {
    override var type: String { return "AmbientLight" }
    override func makeInstance() -> Object3D { return AmbientLight(color: color, intensity) }
}
final class HemisphereLight: Light {
    override var type: String { return "HemisphereLight" }
    var groundColor: Color
    init(_ sky: Int = 0xffffff, _ ground: Int = 0xffffff, _ intensity: Double = 1) {
        groundColor = Color(ground); super.init(sky, intensity)
        position.set(0, 1, 0); up.copy(Vector3(0, 1, 0))
    }
    override func makeInstance() -> Object3D { let l = HemisphereLight(color.getHex(), groundColor.getHex(), intensity); l.color.copy(color); l.groundColor.copy(groundColor); return l }
}
final class DirectionalLight: Light {
    override var type: String { return "DirectionalLight" }
    let target = Object3D()
    override init(_ color: Int = 0xffffff, _ intensity: Double = 1) {
        super.init(color, intensity)
        position.set(0, 1, 0)
        let cam = OrthographicCamera(-5, 5, 5, -5, 0.5, 500)
        shadow = LightShadow(cam)
    }
    override func makeInstance() -> Object3D { let l = DirectionalLight(color.getHex(), intensity); l.color.copy(color); return l }
}
class PointLight: Light {
    override var type: String { return "PointLight" }
    var distance: Double, decay: Double
    /// three-boot 호환 층: decay 기본값 1 (r128 과 동일)
    init(_ color: Int = 0xffffff, _ intensity: Double = 1, _ distance: Double = 0, _ decay: Double = 1) {
        self.distance = distance; self.decay = decay
        super.init(color, intensity)
        shadow = LightShadow(PerspectiveCamera(90, 1, 0.5, 500))
    }
    override func makeInstance() -> Object3D { let l = PointLight(color.getHex(), intensity, distance, decay); l.color.copy(color); return l }
}
final class SpotLight: Light {
    override var type: String { return "SpotLight" }
    var distance: Double, angle: Double, penumbra: Double, decay: Double
    let target = Object3D()
    init(_ color: Int = 0xffffff, _ intensity: Double = 1, _ distance: Double = 0, _ angle: Double = Double.pi / 3, _ penumbra: Double = 0, _ decay: Double = 1) {
        self.distance = distance; self.angle = angle; self.penumbra = penumbra; self.decay = decay
        super.init(color, intensity)
        position.set(0, 1, 0)
        shadow = LightShadow(PerspectiveCamera(50, 1, 0.5, 500))
    }
    override func makeInstance() -> Object3D { let l = SpotLight(color.getHex(), intensity, distance, angle, penumbra, decay); l.color.copy(color); return l }
}
