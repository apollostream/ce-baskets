# Household comparison page. Runs on this computer only (127.0.0.1); see start.sh.
root <- normalizePath(Sys.getenv("CE_ROOT", "..")); assign("root", root, envir = globalenv())
suppressPackageStartupMessages({library(shiny); library(ggplot2)})
for (f in c("run_models", "model_joint", "compare", "answer")) source(file.path(root, "R", paste0(f, ".R")))
MODEL <- readRDS(file.path(root, "data/derived/model.rds")); CPI <- load_cpi(file.path(root, "data/prices")); PHONE <- load_phone(file.path(root, "data/prices"))
ENTRY <- file.path(root, "private", "entries.rds")
LAB <- c(food_home = "Groceries", food_away = "Dining out", housing = "Housing payment", utilities = "Utilities and phone", vehicles = "Vehicle purchases",
  transport_other = "Other transportation", health = "Healthcare", entertainment = "Entertainment", clothing_care = "Clothing and personal care",
  education_childcare = "Education and childcare", contributions = "Gifts and donations", other = "Everything else", total = "Total", total_ex_vehicles = "Total without vehicle purchases", income = "Income before taxes")
HELP <- c(food_home = "Supermarket bills, including household supplies.", food_away = "Restaurants, takeout, school meals, food on trips.",
  housing = "Rent; or mortgage interest, property tax, home insurance and repairs. Leave out mortgage principal.", utilities = "Electricity, gas, water, trash, phone. Internet goes in everything else.",
  vehicles = "Always for the whole 12 months: car, truck or motorcycle price less trade-in. Not loan payments, campers or boats.", transport_other = "Fuel, insurance, repairs, loan interest, leases, fares, flights.",
  health = "Premiums you pay, visits, dental, drugs, supplies.", entertainment = "Streaming, cable, events, hobbies, pets, sports, books. Also campers, boats and RVs.", clothing_care = "Clothes, shoes, laundry, haircuts.",
  education_childcare = "Tuition, supplies, student loan interest, daycare, deposits to education savings (529) accounts.", contributions = "Charity, church, child support, support for others.",
  other = "Internet, furnishings, home services, alcohol, tobacco, hotels, life insurance, fees, credit card interest.")
usd <- function(x) ifelse(is.na(x), "", paste0("$", formatC(round(x), big.mark = ",", format = "d")))
ord <- function(p) { p <- round(p); paste0(p, if (p %% 100 %in% 11:13) "th" else switch(as.character(p %% 10), "1" = "st", "2" = "nd", "3" = "rd", "th")) }
ui <- fluidPage(tags$head(tags$title("Compare my household"), tags$style(HTML("
 body{font:16px/1.5 system-ui,sans-serif;color:#1d2733;background:#fff;max-width:1240px;margin:auto} h1{font-size:28px;margin:22px 0 4px} h2{font-size:20px;margin:26px 0 8px}
 .note{color:#536170;font-size:14px} .help-block{font-size:13px;color:#536170;margin:-10px 0 10px} .warn{background:#fff4dc;border-left:4px solid #b97900;padding:10px 14px;margin:12px 0}
 .big{font-size:18px;margin:6px 0} table{font-variant-numeric:tabular-nums} td,th{padding:5px 12px 5px 0!important} .btn-primary{background:#1c5d8f;border-color:#1c5d8f}"))),
 h1("Compare my household"), p(class = "note", "Your income and spending next to American households like yours. Nothing you type leaves this computer."),
 sidebarLayout(sidebarPanel(width = 4,
  numericInput("income", "Household income before taxes, per year ($)", NA, 0), selectInput("state", "State", sort(rownames(MODEL$rw))),
  selectInput("tenure", "Home", c("Rent" = "renter", "Own, with a mortgage" = "mortgage", "Own, no mortgage" = "owned")),
  fluidRow(column(6, numericInput("size", "People", 2, 1)), column(6, numericInput("kids", "Under 18", 0, 0))),
  fluidRow(column(6, numericInput("age", "Your age", 45, 18)), column(6, numericInput("earners", "Earners", 1, 0))),
  checkboxInput("urban", "Urban or suburban area", TRUE),
  fluidRow(column(6, numericInput("ey", "12 months ending: year", 2026, 2020, 2026)), column(6, numericInput("em", "Month (1-12)", 11, 1, 12))),
  h2("What you spent"), radioButtons("per", NULL, c("Yearly amounts" = 1, "Monthly amounts" = 12), inline = TRUE), p(class = "note", "Leave blank anything you don't know. Blank is not zero."),
  lapply(CATS, function(k) tagList(numericInput(k, LAB[[k]], NA, 0), span(class = "help-block", HELP[[k]]))),
  checkboxInput("gh", "Compare only with households paying about what I pay for housing", FALSE), actionButton("go", "Compare", class = "btn-primary"), checkboxInput("save", "Save my entries on this computer", FALSE)),
 mainPanel(width = 8, uiOutput("res")))) 
server <- function(input, output, session) {
 if (file.exists(ENTRY)) { e <- readRDS(ENTRY); for (k in names(e)) if (is.numeric(e[[k]])) updateNumericInput(session, k, value = e[[k]]) else if (is.logical(e[[k]])) updateCheckboxInput(session, k, value = e[[k]]) else if (k == "per") updateRadioButtons(session, k, selected = e[[k]]) else updateSelectInput(session, k, selected = e[[k]]) }
 ans <- eventReactive(input$go, { validate(need(!is.na(input$income), "Enter your household income."), need(isTRUE(input$size > input$kids), "People must be more than the number under 18."), need(isTRUE(input$em %in% 1:12), "Month must be 1 to 12."))
  ks <- c("income","state","tenure","size","kids","age","earners","urban","ey","em","per",CATS); if (input$save) { saveRDS(setNames(lapply(ks, function(k) input[[k]]), ks), ENTRY); Sys.chmod(ENTRY, "600") }
  sp <- setNames(lapply(CATS, function(k) input[[k]] * if (k == "vehicles") 1 else as.numeric(input$per)), CATS)
  h <- list(income = input$income, size = input$size, kids = input$kids, age = input$age, earners = input$earners, tenure = input$tenure, state = input$state, urban = input$urban, end_year = input$ey, end_month = input$em)
  withProgress(message = "Comparing", tryCatch(answer(h, sp, MODEL, CPI, given_housing = isTRUE(input$gh), phone = PHONE), error = function(e) validate(need(FALSE, conditionMessage(e))))) })
 output$res <- renderUI({ if (!input$go) return(tagList(h2("Fill in the left side and press Compare"), p("Only income and the household details are required. You will see the usual range for each kind of spending even if you leave the amounts blank.")))
  a <- ans(); i <- a$income; r <- a$spending
  tagList(if (a$weak) div(class = "warn", strong("Weak comparison. "), sprintf("Few surveyed households resemble yours (about %d after weighting), so percentiles are hidden and the ranges are rough.", round(a$n_eff))),
   h2("Income"), p(class = "big", if (is.na(i$percentile)) "Too few similar households to rank your income." else if (i$percentile > 99) "Your income is above the 99th percentile." else if (i$percentile < 1) "Your income is below the 1st percentile." else sprintf("Your income is at the %s percentile (give or take %d).", ord(i$percentile), max(1, round(2 * i$se)))),
   p(class = "note", sprintf("Among households of similar size, ages, home type, earners and local prices. The middle one has %s; the middle half have %s to %s.", usd(i$p50), usd(i$p25), usd(i$p75))),
   h2(if (a$given_housing) "Spending, among similar households paying about your housing cost" else "Spending"), p(class = "note", "Bar: the middle half of households like yours. Line: 10th to 90th percentile. Tick: the middle household. Dot: you. Each step on the scale multiplies dollars."),
   plotOutput("plot", height = "520px"), tableOutput("tab"),
   h2("Three whole budgets from households like yours"), p(class = "note", "Simulated yearly budgets near the lower quarter, middle and upper quarter of total spending. They add up, unlike a list of averages."), tableOutput("bask"),
   h2("Read this with care"), tags$ul(tags$li(sprintf("About %d similar households in the 2022-2024 survey support this comparison, after weighting.", round(a$n_eff))),
    tags$li("Local prices are state averages. A costly city and a cheap rural area in one state look the same here."),
    tags$li("Survey households forget some spending. If you track every dollar, you may look like a higher spender than you are."),
    tags$li("Dollars are for your own 12 months. Loan principal, income taxes and retirement saving are not in the total."),
    tags$li("A percentile shows what similar households do, not what is affordable or wise."))) })
 output$plot <- renderPlot({ r <- ans()$spending; r$lab <- factor(LAB[r$item], rev(LAB[r$item])); lo <- 100; f <- function(x) pmax(x, lo); r$zero <- r$p75 <= 0
  d <- r[!r$zero, ]; p <- ggplot(d, aes(y = lab)) + geom_linerange(aes(xmin = f(p10), xmax = f(p90)), color = "#8fa3b5", linewidth = .8) + geom_linerange(aes(xmin = f(p25), xmax = f(p75)), color = "#9cc3de", linewidth = 6) +
   geom_point(aes(x = f(p50)), shape = 124, size = 6, color = "#1c5d8f") + scale_y_discrete(limits = levels(r$lab)) + scale_x_log10(breaks = c(100, 300, 1000, 3000, 10000, 30000, 100000, 300000), labels = function(x) ifelse(x <= lo, "$100 or less", usd(x))) +
   labs(x = NULL, y = NULL) + theme_minimal(base_size = 15) + theme(panel.grid.major.y = element_blank(), panel.grid.minor = element_blank(), axis.text = element_text(color = "#1d2733"))
  if (any(r$zero)) p <- p + geom_text(data = r[r$zero, ], aes(x = lo * 1.25, label = sprintf("%d%% of similar households had none", round(100 - any))), hjust = 0, color = "#536170", size = 4.4)
  y <- r[!is.na(r$yours), ]; if (nrow(y)) p <- p + geom_point(data = y, aes(x = f(yours)), size = 4.5, color = "#c2410c")
  p }, res = 96)
 output$tab <- renderTable({ r <- ans()$spending; data.frame(` ` = LAB[r$item], `You, per year` = usd(r$yours), `Middle half` = paste(usd(r$p25), "to", usd(r$p75)), Middle = usd(r$p50), `Your percentile` = ifelse(is.na(r$percentile), "", ifelse(r$yours == 0, sprintf("none, like %d%%", round(100 - r$any)), sprintf("%s (±%d)", ifelse(r$percentile > 99, "above 99", ifelse(r$percentile < 1, "below 1", round(r$percentile))), pmax(1, round(2 * r$se))))), check.names = FALSE) }, align = "lrrrr")
 output$bask <- renderTable({ b <- ans()$baskets; data.frame(` ` = LAB[colnames(b)], Lower = usd(b[1, ]), Middle = usd(b[2, ]), Higher = usd(b[3, ]), check.names = FALSE) }, align = "lrrr")
}
shinyApp(ui, server)
