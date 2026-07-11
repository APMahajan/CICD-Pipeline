const express = require("express");

const app = express();
const port = process.env.PORT || 3000;

app.get("/", (req, res) => {
  res.send(`
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>CI/CD Pipeline Demo</title>

<style>

*{
margin:0;
padding:0;
box-sizing:border-box;
font-family:Arial,Helvetica,sans-serif;
}

body{
background:#0f172a;
color:white;
}

header{
text-align:center;
padding:80px 20px;
}

header h1{
font-size:55px;
margin-bottom:20px;
color:#38bdf8;
}

header p{
font-size:22px;
color:#cbd5e1;
}

.status{
display:inline-block;
margin-top:25px;
padding:12px 22px;
background:#22c55e;
border-radius:30px;
font-weight:bold;
}

.buttons{
margin-top:40px;
}

.buttons a{
display:inline-block;
margin:10px;
padding:14px 25px;
background:#3b82f6;
color:white;
text-decoration:none;
border-radius:8px;
font-size:18px;
}

.buttons a:hover{
background:#2563eb;
}

.section{
padding:60px 20px;
max-width:1100px;
margin:auto;
}

.section h2{
text-align:center;
margin-bottom:40px;
font-size:38px;
}

.cards{
display:grid;
grid-template-columns:repeat(auto-fit,minmax(220px,1fr));
gap:25px;
}

.card{
background:#1e293b;
padding:30px;
border-radius:12px;
text-align:center;
transition:.3s;
}

.card:hover{
transform:translateY(-8px);
}

.card h3{
margin-top:15px;
}

footer{
padding:35px;
text-align:center;
background:#111827;
margin-top:50px;
}

</style>

</head>

<body>

<header>

<h1>🚀 CI/CD Pipeline Demo</h1>

<p>Automated CI/CD Pipeline using Docker, Jenkins, PostgreSQL & Node.js</p>

<div class="status">
🟢 LIVE
</div>

<div class="buttons">

<a href="/health">Health API</a>

<a href="https://github.com/APMahajan/CICD-Pipeline" target="_blank">GitHub</a>

</div>

</header>

<section class="section">

<h2>🛠 Tech Stack</h2>

<div class="cards">

<div class="card">
<h1>🐳</h1>
<h3>Docker</h3>
</div>

<div class="card">
<h1>⚙</h1>
<h3>Jenkins</h3>
</div>

<div class="card">
<h1>🟩</h1>
<h3>Node.js</h3>
</div>

<div class="card">
<h1>🐘</h1>
<h3>PostgreSQL</h3>
</div>

</div>

</section>

<section class="section">

<h2>✨ Features</h2>

<div class="cards">

<div class="card">✅ Dockerized Application</div>

<div class="card">✅ Jenkins CI/CD Pipeline</div>

<div class="card">✅ Docker Compose</div>

<div class="card">✅ Health Check API</div>

<div class="card">✅ PostgreSQL Integration</div>

<div class="card">✅ GitHub Deployment</div>

</div>

</section>

<footer>

<h3>Developed by Atul Mahajan ❤️</h3>

<p>Version 1.0.0</p>

</footer>

</body>

</html>
`);
});

app.get("/health", (req, res) => {
  res.json({
    status: "healthy",
    timestamp: new Date().toISOString(),
    version: "1.0.0"
  });
});

app.listen(port, () => {
  console.log("Server running on port " + port);
});