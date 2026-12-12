<?php
require_once __DIR__ . '/db.php';

$error = '';
$success = '';
$email = '';

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $email = isset($_POST['email']) && is_string($_POST['email'])
        ? trim($_POST['email'])
        : '';
    $password = isset($_POST['password']) && is_string($_POST['password'])
        ? $_POST['password']
        : '';

    if (!filter_var($email, FILTER_VALIDATE_EMAIL) || $password === '') {
        $error = 'Diesen Benutzer gibt es nicht.';
    } else {
        try {
            $statement = $pdo->prepare(
                'SELECT password_hash FROM users WHERE username = :email LIMIT 1'
            );
            $statement->execute(['email' => $email]);
            $user = $statement->fetch();

            if (!$user || !password_verify($password, $user['password_hash'])) {
                $error = 'Diesen Benutzer gibt es nicht.';
            } else {
                $success = 'Anmeldung erfolgreich.';
            }
        } catch (PDOException $exception) {
            error_log($exception->getMessage());
            $error = 'Die Anmeldung ist momentan nicht möglich. Bitte versuche es später erneut.';
        }
    }
}
?>
<!DOCTYPE html>
<html lang="de">
    <head>
        <meta charset="utf-8"> <!-- UCS Unicode Transformation Format -->
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <title>share-it</title>
        <link href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.8/dist/css/bootstrap.min.css" rel="stylesheet">
        <script src="https://cdn.jsdelivr.net/npm/bootstrap@5.3.8/dist/js/bootstrap.bundle.min.js"></script>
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

            .login-accent {
                color: var(--share-green);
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

            .btn-create-account {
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
                        <p class="text-secondary mb-0">Melde dich bei deinem Konto an</p>
                    </header>

                    <?php if ($error !== ''): ?>
                        <div class="alert alert-danger" role="alert">
                            <?= htmlspecialchars($error, ENT_QUOTES, 'UTF-8') ?>
                        </div>
                    <?php elseif ($success !== ''): ?>
                        <div class="alert alert-success" role="status">
                            <?= htmlspecialchars($success, ENT_QUOTES, 'UTF-8') ?>
                        </div>
                    <?php endif; ?>

                    <form method="post" action="index.php">
                        <div class="mb-3">
                            <label for="email" class="form-label">E-Mail-Adresse</label>
                            <input type="email" class="form-control" id="email" name="email" autocomplete="email" value="<?= htmlspecialchars($email, ENT_QUOTES, 'UTF-8') ?>" required>
                        </div>
                        <div class="mb-4">
                            <label for="password" class="form-label">Passwort</label>
                            <input type="password" class="form-control" id="password" name="password" autocomplete="current-password" required>
                        </div>
                        <button type="submit" class="btn btn-share w-100">Anmelden</button>
                    </form>

                    <div class="text-center my-3">
                        <span class="text-secondary small">Noch kein Konto?</span>
                    </div>
                    <a href="register_test.php" class="btn btn-create-account w-100">Neues Konto erstellen</a>
                </div>
            </div>
        </main>
    </body>
</html>