# TerrainDrift

Godot 4 で作った、地形を走るドリフトゲームです。
A terrain drift driving game made with Godot 4.

<!-- ここにスクリーンショットかGIFを貼ってください。例: -->
<!-- ![screenshot](screenshots/screenshot1.png) -->

---

## 日本語

### 概要

Terrain3D で作った地形の上を、車でドリフトしながら走るゲームです。

### 特徴

- Godot 4 の `VehicleBody3D` を使った車の挙動
- 後輪のグリップを調整した、ドリフトしやすい走り
- [Terrain3D](https://github.com/TokisanGames/Terrain3D) による地形
- ぶつかると車体が変形する表現

### 動作環境

- Godot 4.x(使用しているバージョンに書き換えてください)
- アドオン: Terrain3D

### 遊び方(開き方)

1. このリポジトリをダウンロード、または `git clone` します
2. Godot 4 の「プロジェクトマネージャー」で **インポート** を押し、`project.godot` を選びます
3. Terrain3D が入っていない場合は、`addons` フォルダに導入してください
4. **F5** キーで実行します

### 操作方法

| 操作 | キー |
| --- | --- |
| アクセル | W |
| ブレーキ / バック | S |
| ハンドル | A / D |
| ハンドブレーキ | Space |

※ キーは実際の設定に合わせて書き換えてください。

### クレジット

使用している素材やアドオンの作者名を書いてください。

- Terrain3D: https://github.com/TokisanGames/Terrain3D
- (モデル、音、テクスチャなど)

### ライセンス

ライセンスを決めたら、ここに書いてください。

---

## English

### Overview

A drift driving game set on terrain built with Terrain3D.

### Features

- Car physics built on Godot 4's `VehicleBody3D`
- Rear-wheel grip tuned for drifting
- Terrain powered by [Terrain3D](https://github.com/TokisanGames/Terrain3D)
- Car body deformation on impact

### Requirements

- Godot 4.x (replace with the exact version you use)
- Addon: Terrain3D

### How to Run

1. Download or `git clone` this repository
2. In the Godot 4 Project Manager, click **Import** and select `project.godot`
3. If Terrain3D is missing, install it into the `addons` folder
4. Press **F5** to run

### Controls

| Action | Key |
| --- | --- |
| Accelerate | W |
| Brake / Reverse | S |
| Steer | A / D |
| Handbrake | Space |

Please adjust the keys to match your actual input map.

### Credits

List the authors of any assets and addons you use.

- Terrain3D: https://github.com/TokisanGames/Terrain3D
- (models, sounds, textures, etc.)

### License

Add your license here once you decide on one.
