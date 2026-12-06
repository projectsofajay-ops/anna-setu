# ANNA SETU (अन्नसेतु)

**Bridging Food. Nourishing Lives.**

ANNA SETU is a food rescue and redistribution web application. It connects people and businesses that have surplus edible food (restaurants, hotels, event organisers, hostels, households) with NGOs and community kitchens that need it.

BCA Sixth Semester Final-Year Project.

## Features

- Registration and login for **Donors** and **NGOs** (Supabase Auth)
- Role-based access: Donor, NGO and Administrator
- Donors can list surplus food with photo, category, quantity, preparation time, storage condition, collection deadline, pickup address and a safety declaration
- NGOs can browse food and filter by city, category and quantity
- Urgency badge when less than 3 hours remain; expired listings are hidden
- NGOs request food; donors accept or reject; the NGO confirms collection
- Admin dashboard: platform counts, user list, donation list, suspend users, remove unsafe listings
- Live impact counters on the landing page
- About page (vision, mission, founder, team, FAQ) and food safety guidelines
- Responsive design for desktop and mobile

## Technology

| Part | Technology |
|---|---|
| Frontend | HTML, JavaScript, Tailwind CSS (CDN) |
| Backend and database | Supabase (PostgreSQL) |
| Authentication | Supabase Auth |
| Image storage | Supabase Storage |
| Security | Row Level Security (RLS) policies and secure database functions |
| Hosting | Netlify or Vercel (free tier) |

The project runs within a strict Rs 0 budget using free tiers only.

## Project structure

```
index.html              The complete web application
annasetu-database.sql   Database tables, security rules and functions
images/                 Photos used on the website
logo-icon.svg           Logo (icon)
logo-full.svg           Logo with name and tagline
README.md
.gitignore
```

## Installation

1. Create a free project at https://supabase.com
2. Open **SQL Editor**, paste the contents of `annasetu-database.sql` and click **Run**
3. In Supabase go to **Authentication > Sign In / Providers > Email** and turn off **Confirm email** (for testing)
4. Copy your **Project URL** and **Publishable (anon) key** from **Project Settings > API Keys**
5. Open `index.html` and paste them into `SUPABASE_URL` and `SUPABASE_ANON_KEY` near the top of the script
6. Open `index.html` in a browser, or upload the folder to Netlify or Vercel

### Making an administrator

Register a normal account, then run this in the Supabase SQL Editor (use your own email):

```sql
update public.profiles set role = 'admin'
where id = (select id from auth.users where email = 'YOUR_EMAIL_HERE');
```

## Security notes

- Only the **Publishable (anon)** key is used in the website. It is designed to be public and is protected by Row Level Security.
- **Never** put the Supabase `service_role` / secret key, the database password or the connection string in this repository.
- Users cannot choose the Administrator role at sign-up.
- Request status changes happen only through secure database functions (`respond_request`, `confirm_collection`).

## Testing the main flow

1. Register a donor and add a donation with a photo
2. Register an NGO, open Find food and request the donation
3. Log in as the donor and accept the request
4. Log in as the NGO and confirm collection
5. Log in as the administrator and check the dashboard

## Screenshots

Add screenshots of the main pages in a `screenshots/` folder and list them here.

## Limitations

- Volunteer pickup module, map-based discovery, QR verification, notifications and advanced analytics are not implemented yet.
- ANNA SETU does not guarantee the safety of listed food. Receivers must check food before serving.

## Future enhancements

- Volunteer dashboard and pickup assignment
- Map-based discovery with Leaflet and OpenStreetMap
- Organisation verification workflow
- QR-based collection verification
- Email or SMS notifications
- Charts for impact analytics
- Hindi and Gujarati language support

## Credits

Photographs and illustrations are used for illustration purposes (free-licence stock photos or AI-generated images).
