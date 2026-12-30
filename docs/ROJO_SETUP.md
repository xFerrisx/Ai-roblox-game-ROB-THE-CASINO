# How to run the game in Roblox Studio

There are two ways. Both need the Rojo plugin in Studio.

## Easy path: open the built place file

1. Double-click `RobTheCasino.rbxl` in the project folder. It opens in Roblox Studio.
2. Press **Play** (F5). The server starts and the game UI appears.

The place file is built from the project code. It is not in git. Rebuild it after code changes:

```sh
rojo build default.project.json -o RobTheCasino.rbxl
```

## Live path: connect Studio to `rojo serve`

1. Open a new place in Studio (or open `RobTheCasino.rbxl`).
2. In the project folder, run:

   ```sh
   rojo serve
   ```

3. In Studio, open the **Rojo** plugin and press **Connect**.

Studio now gets the scripts from `src/` on every change.
