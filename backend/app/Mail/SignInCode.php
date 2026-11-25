<?php

namespace App\Mail;

use Illuminate\Mail\Mailable;

class SignInCode extends Mailable
{
    public function __construct(public string $code,public bool $owner=false) {}

    public function build(): self
    {
        return $this->subject($this->owner?'Your GTSC owner sign-in code':'Your GTSC sign-in code')->view('mail.sign-in-code')->text('mail.sign-in-code-text');
    }
}
