<?php
require_once __DIR__ . '/db.php';

$error = '';

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $email = isset($_POST['email']) && is_string($_POST['email'])
        ? trim($_POST['email'])
        : '';
    $password = isset($_POST['password']) && is_string($_POST['password'])
        ? $_POST['password']
        : '';

    if (!filter_var($email, FILTER_VALIDATE_EMAIL)) {
        $error = 'Bitte gib eine gültige E-Mail-Adresse ein.';
    } elseif (strtolower(substr($email, -strlen('@spengergasse.at'))) !== '@spengergasse.at') {
        $error = 'Es sind nur E-Mail-Adressen mit der Endung @spengergasse.at erlaubt.';
    } elseif ($password === '') {
        $error = 'Bitte gib ein Passwort ein.';
    } elseif (mb_strlen($password, 'UTF-8') < 8) {
        $error = 'Das Passwort muss mindestens 8 Zeichen lang sein.';
    } else {
        try {
            $statement = $pdo->prepare('SELECT id FROM users WHERE username = :email LIMIT 1');
            $statement->execute(['email' => $email]);

            if ($statement->fetch()) {
                $error = 'Für diese E-Mail-Adresse existiert bereits ein Benutzer.';
            } else {
                $passwordHash = password_hash($password, PASSWORD_DEFAULT);
                $statement = $pdo->prepare(
                    'INSERT INTO users (username, password_hash) VALUES (:email, :password_hash)'
                );
                $statement->execute([
                    'email' => $email,
                    'password_hash' => $passwordHash,
                ]);

                header('Location: index.php', true, 303);
                exit;
            }
        } catch (PDOException $exception) {
            if (isset($exception->errorInfo[1]) && (int) $exception->errorInfo[1] === 1062) {
                $error = 'Für diese E-Mail-Adresse existiert bereits ein Benutzer.';
            } else {
                error_log($exception->getMessage());
                $error = 'Der Benutzer konnte nicht angelegt werden. Bitte versuche es später erneut.';
            }
        }
    }
}
?>
<!DOCTYPE html>
<html lang="de">
    <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <title>Konto erstellen - share-it</title>
        <link href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.8/dist/css/bootstrap.min.css" rel="stylesheet">
        <style>
            :root {
                --share-green: #198754;
                --share-blue: #0d6efd;
            }

            body {
                min-height: 100vh;
                background: linear-gradient(135deg, #e8f5ee, #e8f1ff);
            }

            .login-card {
                width: 100%;
                max-width: 430px;
                border: 0;
                border-radius: 1rem;
            }

            .login-logo {
                display: block;
                width: 220px;
                max-width: 100%;
                height: auto;
                margin: 0 auto;
            }

            .btn-share {
                --bs-btn-bg: var(--share-green);
                --bs-btn-border-color: var(--share-green);
                --bs-btn-hover-bg: #146c43;
                --bs-btn-hover-border-color: #13653f;
                --bs-btn-color: #fff;
                --bs-btn-hover-color: #fff;
            }

            .btn-back {
                --bs-btn-color: var(--share-blue);
                --bs-btn-border-color: var(--share-blue);
                --bs-btn-hover-bg: var(--share-blue);
                --bs-btn-hover-border-color: var(--share-blue);
                --bs-btn-hover-color: #fff;
            }
        </style>
    </head>
    <body>
        <main class="container min-vh-100 d-flex align-items-center justify-content-center py-5">
            <div class="card login-card shadow-lg">
                <div class="card-body p-4 p-md-5">
                    <header class="text-center mb-4">
                        <img src="images/Share-it.png" alt="share-it" class="login-logo mb-2">
                        <p class="text-secondary mb-0">Erstelle dein share-it Konto</p>
                    </header>

                    <?php if ($error !== ''): ?>
                        <div class="alert alert-danger" role="alert">
                            <?= htmlspecialchars($error, ENT_QUOTES, 'UTF-8') ?>
                        </div>
                    <?php endif; ?>

                    <form method="post" action="register_test.php">
                        <div class="mb-3">
                            <label for="email" class="form-label">E-Mail-Adresse</label>
                            <input
                                type="email"
                                class="form-control"
                                id="email"
                                name="email"
                                autocomplete="email"
                                value="<?= htmlspecialchars(isset($email) ? $email : '', ENT_QUOTES, 'UTF-8') ?>"
                                required
                            >
                        </div>
                        <div class="mb-4">
                            <label for="password" class="form-label">Passwort</label>
                            <input
                                type="password"
                                class="form-control"
                                id="password"
                                name="password"
                                autocomplete="new-password"
                                minlength="8"
                                required
                            >
                        </div>
                        <button type="submit" class="btn btn-share w-100">Konto erstellen</button>
                    </form>

                    <a href="index.php" class="btn btn-back w-100 mt-3">Zurück zur Anmeldung</a>
                </div>
            </div>
        </main>
    </body>
</html>
