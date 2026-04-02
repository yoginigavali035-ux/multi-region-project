const express = require("express");
const path = require("path");

const app = express();
const PORT = 80;

app.use(express.static(path.join(__dirname, "public")));

app.get("/health", (req, res) => {
  res.status(200).send("OK");
});

app.get("/api/region", (req, res) => {
  res.json({ region: "Mumbai Region" });
});

app.listen(PORT, () => {
  console.log(`App running on port ${PORT}`);
});